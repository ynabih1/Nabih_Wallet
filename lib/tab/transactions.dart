import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:wallet/constants/app_strings.dart';
import 'package:wallet/helper/pdf_exporter.dart';
import 'package:wallet/model.dart';
import 'package:wallet/utils/input_formatters.dart';

class TransactionsTab extends StatefulWidget {
  final String currency;
  final String currencySymbol;
  final List<Transaction> transactions;
  final List<Account> accounts;
  final List<Category> categories;
  final Function(String) onDeleteTransaction;
  final Function(Transaction) onUpdateTransaction;

  const TransactionsTab({
    super.key,
    required this.currency,
    required this.currencySymbol,
    required this.transactions,
    required this.accounts,
    required this.categories,
    required this.onDeleteTransaction,
    required this.onUpdateTransaction,
  });

  @override
  State<TransactionsTab> createState() => _TransactionsTabState();
}

class _TransactionsTabState extends State<TransactionsTab> {
  String _selectedPeriod = 'month';
  late DateTime _selectedMonth;

  static const _arabicMonths = [
    'يناير',
    'فبراير',
    'مارس',
    'أبريل',
    'مايو',
    'يونيو',
    'يوليو',
    'أغسطس',
    'سبتمبر',
    'أكتوبر',
    'نوفمبر',
    'ديسمبر',
  ];

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _selectedMonth = DateTime(now.year, now.month);
  }

  void _changeMonth(int delta) {
    setState(() {
      _selectedMonth = DateTime(
        _selectedMonth.year,
        _selectedMonth.month + delta,
      );
    });
  }

  Category _getCategoryById(String categoryId) {
    return widget.categories.firstWhere(
      (c) => c.id == categoryId,
      orElse: () => Category(
        id: 'unknown',
        name: AppStrings.unknownCategory,
        icon: Icons.help_outline,
        color: Colors.grey,
        isExpense: true,
      ),
    );
  }

  Account _getAccountById(String accountId) {
    return widget.accounts.firstWhere(
      (a) => a.id == accountId,
      orElse: () => widget.accounts.isNotEmpty
          ? widget.accounts.first
          : Account(
              id: 'default',
              name: AppStrings.account,
              type: AccountType.wallet,
              initialBalance: 0,
              icon: Icons.account_balance_wallet,
              color: Colors.teal,
            ),
    );
  }

  String _formatCurrency(
    BuildContext context,
    double amount, {
    String? forceSign,
  }) {
    return AppStrings.formatCurrency(
      context,
      amount,
      widget.currency,
      widget.currencySymbol,
      forceSign: forceSign,
    );
  }

  String _formatShortDate(BuildContext context, DateTime date) {
    final isAr = Localizations.maybeLocaleOf(context)?.languageCode == 'ar';
    if (isAr) {
      return '${date.day} ${_arabicMonths[date.month - 1]}';
    }
    return DateFormat('MMM d', 'en_US').format(date);
  }

  String _formatFullDate(BuildContext context, DateTime date) {
    final isAr = Localizations.maybeLocaleOf(context)?.languageCode == 'ar';
    if (isAr) {
      return '${date.day} ${_arabicMonths[date.month - 1]} ${date.year}';
    }
    return DateFormat('MMM d, y', 'en_US').format(date);
  }

  String _formatMonthYear(BuildContext context, DateTime date) {
    final isAr = Localizations.maybeLocaleOf(context)?.languageCode == 'ar';
    return PdfExpenseExporter.formatMonthLabel(
      date.year,
      date.month,
      isArabic: isAr,
    );
  }

  bool _isTransferTransaction(Transaction transaction) =>
      _getCategoryById(transaction.categoryId).name.toLowerCase() == 'transfer';

  List<Transaction> _getFilteredTransactions() {
    switch (_selectedPeriod) {
      case 'month':
        return widget.transactions
            .where(
              (t) =>
                  t.date.year == _selectedMonth.year &&
                  t.date.month == _selectedMonth.month,
            )
            .toList();
      default:
        return widget.transactions.toList();
    }
  }

  Map<String, double> _getCategoryBreakdown() {
    final filtered = _getFilteredTransactions();
    final breakdown = <String, double>{};
    for (final t in filtered.where(
      (t) => !t.isIncome && !_isTransferTransaction(t),
    )) {
      breakdown[t.categoryId] = (breakdown[t.categoryId] ?? 0) + t.amount;
    }
    return breakdown;
  }

  double get _periodSpent => _getFilteredTransactions()
      .where((t) => !t.isIncome && !_isTransferTransaction(t))
      .fold(0.0, (sum, t) => sum + t.amount);

  double get _periodIncome => _getFilteredTransactions()
      .where((t) => t.isIncome && !_isTransferTransaction(t))
      .fold(0.0, (sum, t) => sum + t.amount);

  double get _periodNet => _periodIncome - _periodSpent;

  void _showExportPdfSheet(BuildContext context) {
    final theme = Theme.of(context);
    final isArabic = Localizations.localeOf(context).languageCode == 'ar';
    final displaySymbol = AppStrings.localizedCurrencySymbol(
      context,
      widget.currency,
      widget.currencySymbol,
    );
    final availableMonths = PdfExpenseExporter.getAvailableMonths(
      widget.transactions,
    );

    if (!availableMonths.any(
      (m) => m.year == _selectedMonth.year && m.month == _selectedMonth.month,
    )) {
      availableMonths.insert(0, _selectedMonth);
    }

    PdfExportScope scope = _selectedPeriod == 'all'
        ? PdfExportScope.allMonths
        : PdfExportScope.selectedMonth;
    DateTime selectedPdfMonth = _selectedMonth;
    bool isExporting = false;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheetCtx) => StatefulBuilder(
        builder: (context, setModalState) {
          Future<void> runExport({required bool saveToFile}) async {
            if (widget.transactions.isEmpty) {
              ScaffoldMessenger.of(this.context).showSnackBar(
                SnackBar(content: Text(AppStrings.noExpensesToExport)),
              );
              return;
            }

            setModalState(() => isExporting = true);
            try {
              late final Uint8List pdfBytes;
              late final String fileName;

              if (scope == PdfExportScope.selectedMonth) {
                final report = PdfExpenseExporter.buildMonthReport(
                  year: selectedPdfMonth.year,
                  month: selectedPdfMonth.month,
                  transactions: widget.transactions,
                  categories: widget.categories,
                  isArabic: isArabic,
                );
                pdfBytes = await PdfExpenseExporter.generateSingleMonthPdf(
                  report: report,
                  currencySymbol: displaySymbol,
                  isArabic: isArabic,
                );
                final mm = selectedPdfMonth.month.toString().padLeft(2, '0');
                fileName =
                    'nabih_wallet_report_${selectedPdfMonth.year}_$mm.pdf';
              } else {
                final reports = PdfExpenseExporter.buildAllMonthsReports(
                  transactions: widget.transactions,
                  categories: widget.categories,
                  isArabic: isArabic,
                );
                pdfBytes = await PdfExpenseExporter.generateAllMonthsPdf(
                  months: reports,
                  currencySymbol: displaySymbol,
                  isArabic: isArabic,
                );
                final ts = DateFormat('yyyyMMdd_HHmm').format(DateTime.now());
                fileName = 'nabih_wallet_all_months_$ts.pdf';
              }

              if (saveToFile) {
                final saved = await PdfExpenseExporter.savePdf(
                  bytes: pdfBytes,
                  fileName: fileName,
                );
                if (sheetCtx.mounted) Navigator.pop(sheetCtx);
                if (mounted && saved) {
                  ScaffoldMessenger.of(this.context).showSnackBar(
                    SnackBar(
                      content: Text(AppStrings.pdfSavedSuccess),
                      backgroundColor: Colors.green,
                    ),
                  );
                }
              } else {
                await PdfExpenseExporter.sharePdf(
                  bytes: pdfBytes,
                  fileName: fileName,
                  isArabic: isArabic,
                );
                if (sheetCtx.mounted) Navigator.pop(sheetCtx);
                if (mounted) {
                  ScaffoldMessenger.of(this.context).showSnackBar(
                    SnackBar(content: Text(AppStrings.pdfExportedSuccess)),
                  );
                }
              }
            } catch (e) {
              if (sheetCtx.mounted) {
                setModalState(() => isExporting = false);
              }
              if (mounted) {
                ScaffoldMessenger.of(this.context).showSnackBar(
                  SnackBar(
                    content: Text(
                      AppStrings.format(AppStrings.pdfExportFailed, [
                        e.toString(),
                      ]),
                    ),
                    backgroundColor: Colors.red,
                  ),
                );
              }
            }
          }

          return Container(
            decoration: BoxDecoration(
              color: theme.colorScheme.surface,
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(28),
              ),
            ),
            child: SafeArea(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Center(
                      child: Container(
                        width: 32,
                        height: 4,
                        margin: const EdgeInsets.only(bottom: 20),
                        decoration: BoxDecoration(
                          color: theme.colorScheme.onSurfaceVariant.withOpacity(
                            0.4,
                          ),
                          borderRadius: BorderRadius.circular(2),
                        ),
                      ),
                    ),
                    Row(
                      children: [
                        Container(
                          width: 44,
                          height: 44,
                          decoration: BoxDecoration(
                            color: Colors.red.withOpacity(0.12),
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: const Icon(
                            Icons.picture_as_pdf_rounded,
                            color: Colors.red,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            AppStrings.exportExpenseReport,
                            style: theme.textTheme.titleLarge?.copyWith(
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 20),
                    Text(
                      AppStrings.exportScope,
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 10),
                    SizedBox(
                      width: double.infinity,
                      child: SegmentedButton<PdfExportScope>(
                        segments: [
                          ButtonSegment(
                            value: PdfExportScope.selectedMonth,
                            label: Text(AppStrings.selectedMonth),
                            icon: const Icon(Icons.calendar_month),
                          ),
                          ButtonSegment(
                            value: PdfExportScope.allMonths,
                            label: Text(AppStrings.allMonths),
                            icon: const Icon(Icons.date_range),
                          ),
                        ],
                        selected: {scope},
                        onSelectionChanged: isExporting
                            ? null
                            : (v) => setModalState(() => scope = v.first),
                      ),
                    ),
                    if (scope == PdfExportScope.selectedMonth) ...[
                      const SizedBox(height: 18),
                      Text(
                        AppStrings.selectMonth,
                        style: theme.textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 10),
                      SizedBox(
                        height: 44,
                        child: ListView.separated(
                          scrollDirection: Axis.horizontal,
                          itemCount: availableMonths.length,
                          separatorBuilder: (_, __) => const SizedBox(width: 8),
                          itemBuilder: (_, idx) {
                            final m = availableMonths[idx];
                            final selected =
                                m.year == selectedPdfMonth.year &&
                                m.month == selectedPdfMonth.month;
                            return ChoiceChip(
                              label: Text(
                                PdfExpenseExporter.formatMonthLabel(
                                  m.year,
                                  m.month,
                                  isArabic: isArabic,
                                ),
                              ),
                              selected: selected,
                              onSelected: isExporting
                                  ? null
                                  : (_) => setModalState(
                                      () => selectedPdfMonth = m,
                                    ),
                            );
                          },
                        ),
                      ),
                    ],
                    const SizedBox(height: 24),
                    if (isExporting)
                      const Padding(
                        padding: EdgeInsets.symmetric(vertical: 16),
                        child: Center(child: CircularProgressIndicator()),
                      )
                    else
                      Row(
                        children: [
                          Expanded(
                            child: OutlinedButton.icon(
                              onPressed: () => runExport(saveToFile: true),
                              icon: const Icon(Icons.save_alt_rounded),
                              label: Text(AppStrings.savePdf),
                              style: OutlinedButton.styleFrom(
                                padding: const EdgeInsets.symmetric(
                                  vertical: 14,
                                ),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(14),
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: FilledButton.icon(
                              onPressed: () => runExport(saveToFile: false),
                              icon: const Icon(Icons.share_rounded),
                              label: Text(AppStrings.sharePdf),
                              style: FilledButton.styleFrom(
                                padding: const EdgeInsets.symmetric(
                                  vertical: 14,
                                ),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(14),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    AppStrings.init(context);
    final theme = Theme.of(context);
    final sortedTransactions = _getFilteredTransactions()
      ..sort((a, b) => b.date.compareTo(a.date));

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
      children: [
        SegmentedButton<String>(
          segments: [
            ButtonSegment(
              value: 'month',
              label: Text(AppStrings.month),
              icon: const Icon(Icons.calendar_month),
            ),
            ButtonSegment(
              value: 'all',
              label: Text(AppStrings.allTime),
              icon: const Icon(Icons.calendar_today),
            ),
          ],
          selected: {_selectedPeriod},
          onSelectionChanged: (v) => setState(() => _selectedPeriod = v.first),
        ),
        if (_selectedPeriod == 'month') ...[
          const SizedBox(height: 10),
          _buildMonthNavigator(theme, context),
        ],
        const SizedBox(height: 10),
        FilledButton.tonalIcon(
          onPressed: () => _showExportPdfSheet(context),
          icon: const Icon(Icons.picture_as_pdf_rounded, size: 20),
          label: Text(AppStrings.exportPdf),
          style: FilledButton.styleFrom(
            minimumSize: const Size(double.infinity, 48),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
            ),
          ),
        ),
        const SizedBox(height: 14),
        Row(
          children: [
            Expanded(
              child: _buildStatCard(
                theme,
                icon: Icons.trending_down_rounded,
                iconColor: Colors.red,
                label: AppStrings.spent,
                value: _formatCurrency(context, _periodSpent),
                valueColor: Colors.red,
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _buildStatCard(
                theme,
                icon: Icons.trending_up_rounded,
                iconColor: Colors.green,
                label: AppStrings.income,
                value: _formatCurrency(context, _periodIncome),
                valueColor: Colors.green,
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        _buildNetSummaryBar(context, theme),
        if (_getCategoryBreakdown().isNotEmpty) ...[
          const SizedBox(height: 20),
          Padding(
            padding: const EdgeInsetsDirectional.fromSTEB(4, 0, 0, 10),
            child: Text(
              AppStrings.topCategories,
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          _buildCategoryBreakdown(context, theme),
        ],
        const SizedBox(height: 20),
        Padding(
          padding: const EdgeInsetsDirectional.fromSTEB(4, 0, 0, 10),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                AppStrings.transactions,
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
              Text(
                AppStrings.format(AppStrings.totalCount, [
                  sortedTransactions.length.toString(),
                ]),
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
        if (sortedTransactions.isEmpty)
          _buildEmptyState(theme)
        else
          ...sortedTransactions.map(
            (transaction) => _buildTransactionCard(theme, context, transaction),
          ),
        const SizedBox(height: 140),
      ],
    );
  }

  Widget _buildMonthNavigator(ThemeData theme, BuildContext context) {
    final now = DateTime.now();
    final isCurrentMonth =
        _selectedMonth.year == now.year && _selectedMonth.month == now.month;

    return Material(
      color: theme.colorScheme.secondaryContainer.withOpacity(0.45),
      borderRadius: BorderRadius.circular(16),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            IconButton(
              onPressed: () => _changeMonth(-1),
              icon: const Icon(Icons.chevron_left),
            ),
            InkWell(
              onTap: isCurrentMonth
                  ? null
                  : () => setState(
                      () => _selectedMonth = DateTime(now.year, now.month),
                    ),
              borderRadius: BorderRadius.circular(12),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 6,
                ),
                child: Text(
                  _formatMonthYear(context, _selectedMonth),
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ),
            IconButton(
              onPressed: () => _changeMonth(1),
              icon: const Icon(Icons.chevron_right),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildNetSummaryBar(BuildContext context, ThemeData theme) {
    final net = _periodNet;
    final netColor = net > 0
        ? Colors.green
        : net < 0
        ? Colors.red
        : theme.colorScheme.onSurface;

    return Material(
      color: theme.colorScheme.secondaryContainer.withOpacity(0.5),
      borderRadius: BorderRadius.circular(16),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Row(
              children: [
                Icon(
                  Icons.account_balance_wallet_outlined,
                  size: 18,
                  color: theme.colorScheme.onSurfaceVariant,
                ),
                const SizedBox(width: 8),
                Text(
                  AppStrings.remaining,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
            Text(
              _formatCurrency(context, net, forceSign: net > 0 ? '+' : null),
              style: theme.textTheme.titleSmall?.copyWith(
                fontWeight: FontWeight.w700,
                color: netColor,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildStatCard(
    ThemeData theme, {
    required IconData icon,
    required Color iconColor,
    required String label,
    required String value,
    required Color valueColor,
  }) {
    return Material(
      color: theme.colorScheme.secondaryContainer.withOpacity(0.5),
      borderRadius: BorderRadius.circular(20),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: iconColor.withOpacity(0.12),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(icon, color: iconColor, size: 20),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    label,
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    value,
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                      color: valueColor,
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildCategoryBreakdown(BuildContext context, ThemeData theme) {
    final breakdown = _getCategoryBreakdown();
    final sorted = breakdown.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    final total = breakdown.values.fold(0.0, (s, v) => s + v);

    return Material(
      color: theme.colorScheme.secondaryContainer.withOpacity(0.5),
      borderRadius: BorderRadius.circular(20),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: sorted.map((entry) {
            final category = _getCategoryById(entry.key);
            final pct = total > 0 ? entry.value / total * 100 : 0.0;

            return Padding(
              padding: const EdgeInsets.only(bottom: 14),
              child: Column(
                children: [
                  Row(
                    children: [
                      Container(
                        width: 42,
                        height: 42,
                        decoration: BoxDecoration(
                          color: category.color.withOpacity(0.15),
                          borderRadius: BorderRadius.circular(13),
                        ),
                        child: Icon(
                          category.icon,
                          color: category.color,
                          size: 20,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              category.name,
                              style: theme.textTheme.titleSmall?.copyWith(
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            Text(
                              '${pct.toStringAsFixed(1)}%',
                              style: theme.textTheme.labelSmall?.copyWith(
                                color: theme.colorScheme.onSurfaceVariant,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Text(
                        _formatCurrency(context, entry.value),
                        style: theme.textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(4),
                    child: LinearProgressIndicator(
                      value: pct / 100,
                      minHeight: 5,
                      backgroundColor:
                          theme.colorScheme.surfaceContainerHighest,
                      color: category.color,
                    ),
                  ),
                ],
              ),
            );
          }).toList(),
        ),
      ),
    );
  }

  Widget _buildTransactionCard(
    ThemeData theme,
    BuildContext context,
    Transaction transaction,
  ) {
    final category = _getCategoryById(transaction.categoryId);
    final account = _getAccountById(transaction.accountId);
    final isTransfer = _isTransferTransaction(transaction);
    final itemColor = isTransfer ? theme.colorScheme.primary : category.color;

    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Material(
        color: theme.colorScheme.secondaryContainer.withOpacity(0.5),
        borderRadius: BorderRadius.circular(20),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => _showTransactionOptionsDialog(context, transaction),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            child: Row(
              children: [
                Container(
                  width: 48,
                  height: 48,
                  decoration: BoxDecoration(
                    color: itemColor.withOpacity(0.15),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Icon(
                    isTransfer ? Icons.swap_horiz : category.icon,
                    color: itemColor,
                    size: 22,
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        isTransfer ? AppStrings.transfer : category.name,
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Row(
                        children: [
                          Icon(
                            account.icon,
                            size: 12,
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                          const SizedBox(width: 4),
                          Text(
                            account.name,
                            style: theme.textTheme.labelSmall?.copyWith(
                              color: theme.colorScheme.onSurfaceVariant,
                            ),
                          ),
                          Text(
                            ' • ${_formatShortDate(context, transaction.date)}',
                            style: theme.textTheme.labelSmall?.copyWith(
                              color: theme.colorScheme.onSurfaceVariant,
                            ),
                          ),
                          if (transaction.note.isNotEmpty) ...[
                            Text(
                              ' • ',
                              style: theme.textTheme.labelSmall?.copyWith(
                                color: theme.colorScheme.onSurfaceVariant,
                              ),
                            ),
                            Flexible(
                              child: Text(
                                transaction.note,
                                style: theme.textTheme.labelSmall?.copyWith(
                                  color: theme.colorScheme.onSurfaceVariant,
                                ),
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                Text(
                  _formatCurrency(
                    context,
                    transaction.amount,
                    forceSign: transaction.isIncome ? '+' : '-',
                  ),
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                    color: isTransfer
                        ? theme.colorScheme.primary
                        : (transaction.isIncome ? Colors.green : Colors.red),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildEmptyState(ThemeData theme) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 48),
        child: Column(
          children: [
            Container(
              width: 72,
              height: 72,
              decoration: BoxDecoration(
                color: theme.colorScheme.secondaryContainer.withOpacity(0.5),
                borderRadius: BorderRadius.circular(22),
              ),
              child: Icon(
                Icons.receipt_long_outlined,
                size: 36,
                color: theme.colorScheme.onSecondaryContainer,
              ),
            ),
            const SizedBox(height: 16),
            Text(
              AppStrings.noTransactionsInPeriod,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _showTransactionOptionsDialog(
    BuildContext context,
    Transaction transaction,
  ) {
    final theme = Theme.of(context);
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (context) => Container(
        decoration: BoxDecoration(
          color: theme.colorScheme.surface,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
        ),
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 32,
                  height: 4,
                  margin: const EdgeInsets.only(bottom: 20),
                  decoration: BoxDecoration(
                    color: theme.colorScheme.onSurfaceVariant.withOpacity(0.4),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
                ListTile(
                  leading: Icon(Icons.edit, color: theme.colorScheme.primary),
                  title: Text(AppStrings.editTransaction),
                  onTap: () {
                    Navigator.pop(context);
                    _showEditTransactionDialog(context, transaction);
                  },
                ),
                ListTile(
                  leading: Icon(Icons.delete, color: theme.colorScheme.error),
                  title: Text(AppStrings.deleteTransaction),
                  onTap: () {
                    Navigator.pop(context);
                    _showDeleteConfirmationDialog(context, transaction);
                  },
                ),
                ListTile(
                  leading: const Icon(Icons.close),
                  title: Text(AppStrings.cancel),
                  onTap: () => Navigator.pop(context),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  void _showDeleteConfirmationDialog(
    BuildContext context,
    Transaction transaction,
  ) {
    final theme = Theme.of(context);
    final category = _getCategoryById(transaction.categoryId);
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(AppStrings.deleteTransaction),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(AppStrings.deleteTransactionConfirm),
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: theme.colorScheme.surfaceContainerHighest,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Row(
                children: [
                  Icon(category.icon, color: category.color, size: 20),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          category.name,
                          style: theme.textTheme.bodyMedium?.copyWith(
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        Text(
                          _formatFullDate(context, transaction.date),
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Text(
                    _formatCurrency(context, transaction.amount),
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.bold,
                      color: transaction.isIncome ? Colors.green : Colors.red,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(AppStrings.cancel),
          ),
          FilledButton(
            onPressed: () {
              widget.onDeleteTransaction(transaction.id);
              Navigator.pop(context);
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text(AppStrings.transactionDeleted),
                  duration: const Duration(seconds: 2),
                ),
              );
            },
            style: FilledButton.styleFrom(
              backgroundColor: theme.colorScheme.error,
            ),
            child: Text(AppStrings.delete),
          ),
        ],
      ),
    );
  }

  void _showEditTransactionDialog(
    BuildContext context,
    Transaction transaction,
  ) {
    final amountController = TextEditingController(
      text: NumberFormat('#,##0', 'en_US').format(transaction.amount),
    );
    final noteController = TextEditingController(text: transaction.note);
    final displaySymbol = AppStrings.localizedCurrencySymbol(
      context,
      widget.currency,
      widget.currencySymbol,
    );

    String transactionType = _isTransferTransaction(transaction)
        ? 'transfer'
        : (transaction.isIncome ? 'income' : 'expense');
    Account selectedAccount = _getAccountById(transaction.accountId);
    Category selectedCategory = _getCategoryById(transaction.categoryId);
    DateTime selectedDate = transaction.date;
    final theme = Theme.of(context);

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) => Container(
          decoration: BoxDecoration(
            color: theme.colorScheme.surface,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
          ),
          padding: EdgeInsets.only(
            bottom: MediaQuery.of(context).viewInsets.bottom,
          ),
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 32,
                    height: 4,
                    margin: const EdgeInsets.only(bottom: 20),
                    decoration: BoxDecoration(
                      color: theme.colorScheme.onSurfaceVariant.withOpacity(0.4),
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                Text(
                  AppStrings.editTransaction,
                  style: theme.textTheme.headlineSmall?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 20),
                SegmentedButton<String>(
                  segments: [
                    ButtonSegment(
                      value: 'expense',
                      label: Text(AppStrings.expense),
                      icon: const Icon(Icons.remove_circle_outline),
                    ),
                    ButtonSegment(
                      value: 'income',
                      label: Text(AppStrings.income),
                      icon: const Icon(Icons.add_circle_outline),
                    ),
                    ButtonSegment(
                      value: 'transfer',
                      label: Text(AppStrings.transfer),
                      icon: const Icon(Icons.swap_horiz),
                    ),
                  ],
                  selected: {transactionType},
                  onSelectionChanged: (v) {
                    setDialogState(() {
                      transactionType = v.first;
                      if (transactionType != 'transfer') {
                        selectedCategory = widget.categories.firstWhere(
                          (c) =>
                              c.isExpense != (transactionType == 'income') &&
                              c.name != 'Transfer',
                          orElse: () => widget.categories.first,
                        );
                      }
                    });
                  },
                ),
                const SizedBox(height: 24),
                Material(
                  color: theme.colorScheme.secondaryContainer,
                  borderRadius: BorderRadius.circular(20),
                  child: Padding(
                    padding: const EdgeInsets.all(20),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          AppStrings.amount,
                          style: theme.textTheme.labelLarge?.copyWith(
                            color: theme.colorScheme.onSecondaryContainer,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 8),
                        TextField(
                          controller: amountController,
                          keyboardType: TextInputType.number,
                          style: theme.textTheme.displaySmall?.copyWith(
                            fontWeight: FontWeight.bold,
                          ),
                          decoration: InputDecoration(
                            border: InputBorder.none,
                            hintText: '0',
                            prefixText: '$displaySymbol ',
                            prefixStyle: theme.textTheme.displaySmall?.copyWith(
                              fontWeight: FontWeight.bold,
                              color: theme.colorScheme.primary,
                            ),
                            contentPadding: EdgeInsets.zero,
                          ),
                          inputFormatters: [ThousandsSeparatorInputFormatter()],
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 20),
                Text(
                  AppStrings.account,
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: widget.accounts.map((acc) {
                    return FilterChip(
                      selected: selectedAccount.id == acc.id,
                      label: Text(acc.name),
                      avatar: Icon(acc.icon, size: 16, color: acc.color),
                      onSelected: (s) {
                        if (s) setDialogState(() => selectedAccount = acc);
                      },
                    );
                  }).toList(),
                ),
                if (transactionType != 'transfer') ...[
                  const SizedBox(height: 20),
                  Text(
                    AppStrings.category,
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: widget.categories
                        .where(
                          (c) =>
                              c.isExpense != (transactionType == 'income') &&
                              c.name != 'Transfer',
                        )
                        .map((cat) {
                          return FilterChip(
                            selected: selectedCategory.id == cat.id,
                            label: Text(cat.name),
                            avatar: Icon(cat.icon, size: 16, color: cat.color),
                            onSelected: (s) {
                              if (s) {
                                setDialogState(() => selectedCategory = cat);
                              }
                            },
                          );
                        })
                        .toList(),
                  ),
                ],
                const SizedBox(height: 20),
                InkWell(
                  onTap: () async {
                    final picked = await showDatePicker(
                      context: context,
                      initialDate: selectedDate,
                      firstDate: DateTime(2020),
                      lastDate: DateTime.now().add(const Duration(days: 365)),
                    );
                    if (picked != null) {
                      setDialogState(() => selectedDate = picked);
                    }
                  },
                  borderRadius: BorderRadius.circular(14),
                  child: Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: theme.colorScheme.surfaceContainerHighest,
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          Icons.calendar_today,
                          color: theme.colorScheme.primary,
                          size: 20,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            _formatFullDate(context, selectedDate),
                            style: theme.textTheme.bodyLarge,
                          ),
                        ),
                        const Icon(Icons.chevron_right),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: noteController,
                  decoration: InputDecoration(
                    labelText: AppStrings.noteOptional,
                    filled: true,
                    fillColor: theme.colorScheme.surfaceContainerHighest,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide: BorderSide.none,
                    ),
                    prefixIcon: const Icon(Icons.note_outlined),
                  ),
                  maxLines: 2,
                ),
                const SizedBox(height: 24),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        onPressed: () => Navigator.pop(context),
                        style: OutlinedButton.styleFrom(
                          padding: const EdgeInsets.symmetric(vertical: 16),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        child: Text(AppStrings.cancel),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      flex: 2,
                      child: FilledButton(
                        onPressed: () {
                          final clean = ThousandsSeparatorInputFormatter
                              .normalizeDigits(amountController.text);
                          if (clean.isEmpty) return;
                          final amount = double.tryParse(clean);
                          if (amount == null) return;
                          final transferCat = widget.categories.firstWhere(
                            (c) => c.name == 'Transfer',
                            orElse: () => selectedCategory,
                          );
                          widget.onUpdateTransaction(
                            Transaction(
                              id: transaction.id,
                              amount: amount,
                              isIncome: transactionType == 'income',
                              date: selectedDate,
                              accountId: selectedAccount.id,
                              categoryId: transactionType == 'transfer'
                                  ? transferCat.id
                                  : selectedCategory.id,
                              note: noteController.text.trim(),
                            ),
                          );
                          Navigator.pop(context);
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text(AppStrings.transactionUpdated),
                              duration: const Duration(seconds: 2),
                            ),
                          );
                        },
                        style: FilledButton.styleFrom(
                          padding: const EdgeInsets.symmetric(vertical: 16),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        child: Text(AppStrings.saveChanges),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
