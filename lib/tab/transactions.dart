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
  final VoidCallback? onAddTransactionPressed;

  const TransactionsTab({
    super.key,
    required this.currency,
    required this.currencySymbol,
    required this.transactions,
    required this.accounts,
    required this.categories,
    required this.onDeleteTransaction,
    required this.onUpdateTransaction,
    this.onAddTransactionPressed,
  });

  @override
  TransactionsTabState createState() => TransactionsTabState();
}

class TransactionsTabState extends State<TransactionsTab> {
  String _selectedPeriod = 'this_month';
  late final ValueNotifier<List<Transaction>> _transactionsNotifier;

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
    _transactionsNotifier = ValueNotifier<List<Transaction>>(
      List<Transaction>.from(widget.transactions),
    );
  }

  @override
  void didUpdateWidget(covariant TransactionsTab oldWidget) {
    super.didUpdateWidget(oldWidget);
    _transactionsNotifier.value = List<Transaction>.from(widget.transactions);
  }

  @override
  void dispose() {
    _transactionsNotifier.dispose();
    super.dispose();
  }

  // Called from HomeScreen AppBar PDF action button
  void exportCurrentScopePdf() {
    if (_selectedPeriod == 'this_month') {
      final now = DateTime.now();
      _showPdfExportSheet(
        context,
        scope: PdfExportScope.selectedMonth,
        year: now.year,
        month: now.month,
      );
    } else {
      _showPdfExportSheet(context, scope: PdfExportScope.allMonths);
    }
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

  bool _isTransferTransaction(Transaction transaction) =>
      _getCategoryById(transaction.categoryId).name.toLowerCase() == 'transfer';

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

  String _formatFullDate(BuildContext context, DateTime date) {
    final isAr = Localizations.maybeLocaleOf(context)?.languageCode == 'ar';
    if (isAr) {
      return '${date.day} ${_arabicMonths[date.month - 1]} ${date.year}';
    }
    return DateFormat('MMM d, y', 'en_US').format(date);
  }

  String _monthNameOnly(BuildContext context, int month) {
    final isAr = Localizations.maybeLocaleOf(context)?.languageCode == 'ar';
    if (isAr) return _arabicMonths[month - 1];
    return DateFormat('MMMM', 'en_US').format(DateTime(2026, month));
  }

  String _formatMonthLabel(BuildContext context, int year, int month) {
    final isAr = Localizations.maybeLocaleOf(context)?.languageCode == 'ar';
    return PdfExpenseExporter.formatMonthLabel(year, month, isArabic: isAr);
  }

  List<Transaction> _nonTransferTransactions(List<Transaction> source) =>
      source.where((t) => !_isTransferTransaction(t)).toList();

  List<Transaction> _monthTransactions(
    List<Transaction> source,
    int year,
    int month,
  ) {
    return source
        .where(
          (t) =>
              !_isTransferTransaction(t) &&
              t.date.year == year &&
              t.date.month == month,
        )
        .toList();
  }

  Map<String, _CategoryAggregate> _computeCategoryBreakdown(
    List<Transaction> scopedTransactions,
  ) {
    final map = <String, _CategoryAggregate>{};
    for (final t in scopedTransactions.where((t) => !t.isIncome)) {
      final existing = map[t.categoryId];
      if (existing == null) {
        map[t.categoryId] = _CategoryAggregate(amount: t.amount, count: 1);
      } else {
        map[t.categoryId] = _CategoryAggregate(
          amount: existing.amount + t.amount,
          count: existing.count + 1,
        );
      }
    }
    return map;
  }

  List<_MonthHistoryEntry> _buildMonthsHistory(List<Transaction> source) {
    final grouped = <String, _MonthHistoryEntry>{};
    for (final t in _nonTransferTransactions(source)) {
      final key = '${t.date.year}-${t.date.month}';
      final current = grouped[key];
      final spentDelta = t.isIncome ? 0.0 : t.amount;
      if (current == null) {
        grouped[key] = _MonthHistoryEntry(
          year: t.date.year,
          month: t.date.month,
          totalSpent: spentDelta,
          transactionCount: 1,
        );
      } else {
        grouped[key] = _MonthHistoryEntry(
          year: current.year,
          month: current.month,
          totalSpent: current.totalSpent + spentDelta,
          transactionCount: current.transactionCount + 1,
        );
      }
    }
    final list = grouped.values.toList()
      ..sort((a, b) {
        final cmpYear = b.year.compareTo(a.year);
        return cmpYear != 0 ? cmpYear : b.month.compareTo(a.month);
      });
    return list;
  }

  // ── Navigation to Independent Sub-Screens ─────────────────────────────────

  void _openMonthDetails(BuildContext context, int year, int month) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => _MonthDetailsScreen(
          year: year,
          month: month,
          monthLabel: _formatMonthLabel(context, year, month),
          monthNameOnly: _monthNameOnly(context, month),
          currency: widget.currency,
          currencySymbol: widget.currencySymbol,
          transactionsNotifier: _transactionsNotifier,
          categories: widget.categories,
          getCategoryById: _getCategoryById,
          isTransferTransaction: _isTransferTransaction,
          formatCurrency: _formatCurrency,
          onOpenCategoryDetails: (cat, scopedLabel) => _openCategoryDetails(
            context,
            category: cat,
            scopeLabel: scopedLabel,
            year: year,
            month: month,
          ),
          onOpenTypeTransactions: (isIncome, scopedLabel) =>
              _openTypeTransactions(
                context,
                isIncome: isIncome,
                scopeLabel: scopedLabel,
                year: year,
                month: month,
              ),
          onExportMonthPdf: () => _showPdfExportSheet(
            context,
            scope: PdfExportScope.selectedMonth,
            year: year,
            month: month,
          ),
        ),
      ),
    );
  }

  void _openCategoryDetails(
    BuildContext context, {
    required Category category,
    required String scopeLabel,
    int? year,
    int? month,
  }) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => _CategoryDetailsScreen(
          category: category,
          scopeLabel: scopeLabel,
          year: year,
          month: month,
          transactionsNotifier: _transactionsNotifier,
          isTransferTransaction: _isTransferTransaction,
          formatCurrency: _formatCurrency,
          formatFullDate: _formatFullDate,
          onTransactionTap: _showTransactionOptionsDialog,
        ),
      ),
    );
  }

  void _openTypeTransactions(
    BuildContext context, {
    required bool isIncome,
    required String scopeLabel,
    int? year,
    int? month,
  }) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => _TypeTransactionsScreen(
          isIncome: isIncome,
          scopeLabel: scopeLabel,
          year: year,
          month: month,
          transactionsNotifier: _transactionsNotifier,
          getCategoryById: _getCategoryById,
          isTransferTransaction: _isTransferTransaction,
          formatCurrency: _formatCurrency,
          formatFullDate: _formatFullDate,
          onTransactionTap: _showTransactionOptionsDialog,
        ),
      ),
    );
  }

  // ── Scoped PDF Export Sheet ──────────────────────────────────────────────

  void _showPdfExportSheet(
    BuildContext hostContext, {
    required PdfExportScope scope,
    int? year,
    int? month,
  }) {
    final theme = Theme.of(hostContext);
    final isArabic = Localizations.localeOf(hostContext).languageCode == 'ar';
    final displaySymbol = AppStrings.localizedCurrencySymbol(
      hostContext,
      widget.currency,
      widget.currencySymbol,
    );
    final messenger = ScaffoldMessenger.of(hostContext);

    final targetNow = DateTime.now();
    final targetYear = year ?? targetNow.year;
    final targetMonth = month ?? targetNow.month;

    final reportTitle = scope == PdfExportScope.selectedMonth
        ? AppStrings.format(AppStrings.exportReportFor, [
            PdfExpenseExporter.formatMonthLabel(
              targetYear,
              targetMonth,
              isArabic: isArabic,
            ),
          ])
        : AppStrings.allMonthsReport;

    bool isExporting = false;

    showModalBottomSheet(
      context: hostContext,
      backgroundColor: Colors.transparent,
      builder: (sheetCtx) => StatefulBuilder(
        builder: (context, setModalState) {
          Future<void> runExport({required bool saveToFile}) async {
            final currentList = _transactionsNotifier.value;
            final scopedList = scope == PdfExportScope.selectedMonth
                ? _monthTransactions(currentList, targetYear, targetMonth)
                : _nonTransferTransactions(currentList);

            if (scopedList.isEmpty) {
              if (sheetCtx.mounted) Navigator.pop(sheetCtx);
              messenger.showSnackBar(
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
                  year: targetYear,
                  month: targetMonth,
                  transactions: currentList,
                  categories: widget.categories,
                  isArabic: isArabic,
                );
                pdfBytes = await PdfExpenseExporter.generateSingleMonthPdf(
                  report: report,
                  currencySymbol: displaySymbol,
                  isArabic: isArabic,
                );
                final mm = targetMonth.toString().padLeft(2, '0');
                fileName = 'nabih_wallet_report_${targetYear}_$mm.pdf';
              } else {
                final reports = PdfExpenseExporter.buildAllMonthsReports(
                  transactions: currentList,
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
                if (saved) {
                  messenger.showSnackBar(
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
                messenger.showSnackBar(
                  SnackBar(content: Text(AppStrings.pdfExportedSuccess)),
                );
              }
            } catch (e) {
              if (sheetCtx.mounted) {
                setModalState(() => isExporting = false);
              }
              messenger.showSnackBar(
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

          return Container(
            decoration: BoxDecoration(
              color: theme.colorScheme.surfaceContainerLow,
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
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                AppStrings.exportPdf,
                                style: theme.textTheme.titleLarge?.copyWith(
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              Text(
                                reportTitle,
                                style: theme.textTheme.bodySmall?.copyWith(
                                  color: theme.colorScheme.onSurfaceVariant,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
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
                            child: FilledButton.icon(
                              onPressed: () => runExport(saveToFile: true),
                              icon: const Icon(Icons.save_alt_rounded),
                              label: Text(AppStrings.savePdf),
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
                          const SizedBox(width: 12),
                          Expanded(
                            child: OutlinedButton.icon(
                              onPressed: () => runExport(saveToFile: false),
                              icon: const Icon(Icons.share_rounded),
                              label: Text(AppStrings.sharePdf),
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

  // ── Main Build ─────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    AppStrings.init(context);
    final theme = Theme.of(context);
    final now = DateTime.now();

    return ValueListenableBuilder<List<Transaction>>(
      valueListenable: _transactionsNotifier,
      builder: (context, allTransactions, _) {
        final isThisMonth = _selectedPeriod == 'this_month';
        final scopedTransactions = isThisMonth
            ? _monthTransactions(allTransactions, now.year, now.month)
            : _nonTransferTransactions(allTransactions);

        final spent = scopedTransactions
            .where((t) => !t.isIncome)
            .fold(0.0, (s, t) => s + t.amount);
        final income = scopedTransactions
            .where((t) => t.isIncome)
            .fold(0.0, (s, t) => s + t.amount);
        final net = income - spent;

        final breakdown = _computeCategoryBreakdown(scopedTransactions);
        final currentMonthName = _monthNameOnly(context, now.month);
        final currentMonthLabel = _formatMonthLabel(
          context,
          now.year,
          now.month,
        );
        final scopeLabel = isThisMonth ? currentMonthLabel : AppStrings.allTime;

        return ListView(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
          children: [
            SegmentedButton<String>(
              segments: [
                ButtonSegment(
                  value: 'this_month',
                  label: Text(AppStrings.thisMonth),
                  icon: const Icon(Icons.calendar_today),
                ),
                ButtonSegment(
                  value: 'all',
                  label: Text(AppStrings.allTime),
                  icon: const Icon(Icons.date_range),
                ),
              ],
              selected: {_selectedPeriod},
              onSelectionChanged: (v) =>
                  setState(() => _selectedPeriod = v.first),
            ),
            const SizedBox(height: 16),
            if (scopedTransactions.isEmpty)
              _buildEmptyState(
                context,
                theme,
                message: isThisMonth
                    ? AppStrings.format(AppStrings.noTransactionsInMonth, [
                        currentMonthLabel,
                      ])
                    : AppStrings.noTransactionsInPeriod,
              )
            else ...[
              Row(
                children: [
                  Expanded(
                    child: _buildStatCard(
                      theme,
                      icon: Icons.trending_down_rounded,
                      iconColor: Colors.red,
                      label: isThisMonth
                          ? AppStrings.spent
                          : AppStrings.totalSpent,
                      value: _formatCurrency(context, spent),
                      valueColor: Colors.red,
                      onTap: () => _openTypeTransactions(
                        context,
                        isIncome: false,
                        scopeLabel: scopeLabel,
                        year: isThisMonth ? now.year : null,
                        month: isThisMonth ? now.month : null,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _buildStatCard(
                      theme,
                      icon: Icons.trending_up_rounded,
                      iconColor: Colors.green,
                      label: isThisMonth
                          ? AppStrings.income
                          : AppStrings.totalIncome,
                      value: _formatCurrency(context, income),
                      valueColor: Colors.green,
                      onTap: () => _openTypeTransactions(
                        context,
                        isIncome: true,
                        scopeLabel: scopeLabel,
                        year: isThisMonth ? now.year : null,
                        month: isThisMonth ? now.month : null,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              _buildNetSummaryBar(
                context,
                theme,
                label: isThisMonth
                    ? AppStrings.format(AppStrings.remainingFor, [
                        currentMonthName,
                      ])
                    : AppStrings.totalRemaining,
                net: net,
              ),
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
              if (breakdown.isEmpty)
                _buildInfoCard(theme, AppStrings.noExpensesInPeriod)
              else
                _buildCategoryBreakdown(
                  context,
                  theme,
                  breakdown,
                  onCategoryTap: (category) => _openCategoryDetails(
                    context,
                    category: category,
                    scopeLabel: scopeLabel,
                    year: isThisMonth ? now.year : null,
                    month: isThisMonth ? now.month : null,
                  ),
                ),
              if (!isThisMonth) ...[
                const SizedBox(height: 20),
                Padding(
                  padding: const EdgeInsetsDirectional.fromSTEB(4, 0, 0, 10),
                  child: Text(
                    AppStrings.monthsHistory,
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                _buildMonthsHistorySection(context, theme, allTransactions),
              ],
            ],
            const SizedBox(height: 140),
          ],
        );
      },
    );
  }

  Widget _buildStatCard(
    ThemeData theme, {
    required IconData icon,
    required Color iconColor,
    required String label,
    required String value,
    required Color valueColor,
    VoidCallback? onTap,
  }) {
    return Material(
      color: theme.colorScheme.secondaryContainer.withOpacity(0.55),
      borderRadius: BorderRadius.circular(20),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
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
                      overflow: TextOverflow.ellipsis,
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
      ),
    );
  }

  Widget _buildNetSummaryBar(
    BuildContext context,
    ThemeData theme, {
    required String label,
    required double net,
  }) {
    final netColor = net > 0
        ? Colors.green
        : net < 0
        ? Colors.red
        : theme.colorScheme.onSurface;

    return Material(
      color: theme.colorScheme.secondaryContainer.withOpacity(0.55),
      borderRadius: BorderRadius.circular(16),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Expanded(
              child: Row(
                children: [
                  Icon(
                    Icons.account_balance_wallet_outlined,
                    size: 18,
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                  const SizedBox(width: 8),
                  Flexible(
                    child: Text(
                      label,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                        fontWeight: FontWeight.w600,
                      ),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 12),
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

  Widget _buildCategoryBreakdown(
    BuildContext context,
    ThemeData theme,
    Map<String, _CategoryAggregate> breakdown, {
    required Function(Category) onCategoryTap,
  }) {
    final sorted = breakdown.entries.toList()
      ..sort((a, b) => b.value.amount.compareTo(a.value.amount));
    final total = breakdown.values.fold(0.0, (s, v) => s + v.amount);

    return Material(
      color: theme.colorScheme.secondaryContainer.withOpacity(0.55),
      borderRadius: BorderRadius.circular(20),
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: sorted.asMap().entries.map((entry) {
          final isLast = entry.key == sorted.length - 1;
          final catEntry = entry.value;
          final category = _getCategoryById(catEntry.key);
          final agg = catEntry.value;
          final pct = total > 0 ? agg.amount / total * 100 : 0.0;

          return InkWell(
            onTap: () => onCategoryTap(category),
            child: Padding(
              padding: EdgeInsets.fromLTRB(
                16,
                14,
                16,
                isLast ? 16 : 12,
              ),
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
                              '${pct.toStringAsFixed(1)}% • ${AppStrings.formatTransactionCount(context, agg.count)}',
                              style: theme.textTheme.labelSmall?.copyWith(
                                color: theme.colorScheme.onSurfaceVariant,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Text(
                        _formatCurrency(context, agg.amount),
                        style: theme.textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(width: 4),
                      Icon(
                        Icons.chevron_right,
                        size: 18,
                        color: theme.colorScheme.onSurfaceVariant,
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
            ),
          );
        }).toList(),
      ),
    );
  }

  Widget _buildMonthsHistorySection(
    BuildContext context,
    ThemeData theme,
    List<Transaction> allTransactions,
  ) {
    final months = _buildMonthsHistory(allTransactions);
    if (months.isEmpty) {
      return _buildInfoCard(theme, AppStrings.noTransactionsInPeriod);
    }

    return Column(
      children: months.map((entry) {
        final label = _formatMonthLabel(context, entry.year, entry.month);
        return Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Material(
            color: theme.colorScheme.secondaryContainer.withOpacity(0.55),
            borderRadius: BorderRadius.circular(20),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: () => _openMonthDetails(context, entry.year, entry.month),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 14,
                ),
                child: Row(
                  children: [
                    Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                        color: theme.colorScheme.primary.withOpacity(0.12),
                        borderRadius: BorderRadius.circular(13),
                      ),
                      child: Icon(
                        Icons.calendar_month_rounded,
                        color: theme.colorScheme.primary,
                        size: 22,
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            label,
                            style: theme.textTheme.titleMedium?.copyWith(
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            AppStrings.formatTransactionCount(
                              context,
                              entry.transactionCount,
                            ),
                            style: theme.textTheme.labelSmall?.copyWith(
                              color: theme.colorScheme.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 12),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Text(
                          _formatCurrency(context, entry.totalSpent),
                          style: theme.textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.w700,
                            color: Colors.red,
                          ),
                        ),
                        Text(
                          AppStrings.spent,
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(width: 6),
                    Icon(
                      Icons.chevron_right,
                      size: 20,
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      }).toList(),
    );
  }

  Widget _buildInfoCard(ThemeData theme, String message) {
    return Material(
      color: theme.colorScheme.secondaryContainer.withOpacity(0.4),
      borderRadius: BorderRadius.circular(18),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 24, horizontal: 16),
        child: Center(
          child: Text(
            message,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildEmptyState(
    BuildContext context,
    ThemeData theme, {
    required String message,
  }) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 48, horizontal: 16),
        child: Column(
          children: [
            Container(
              width: 76,
              height: 76,
              decoration: BoxDecoration(
                color: theme.colorScheme.secondaryContainer.withOpacity(0.55),
                borderRadius: BorderRadius.circular(24),
              ),
              child: Icon(
                Icons.receipt_long_outlined,
                size: 38,
                color: theme.colorScheme.onSecondaryContainer,
              ),
            ),
            const SizedBox(height: 16),
            Text(
              message,
              style: theme.textTheme.titleMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
                fontWeight: FontWeight.w600,
              ),
              textAlign: TextAlign.center,
            ),
            if (widget.onAddTransactionPressed != null) ...[
              const SizedBox(height: 20),
              FilledButton.tonalIcon(
                onPressed: widget.onAddTransactionPressed,
                icon: const Icon(Icons.add),
                label: Text(AppStrings.addTransaction),
                style: FilledButton.styleFrom(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 24,
                    vertical: 14,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  // ── Shared Transaction Edit / Delete Modals ───────────────────────────────

  void _showTransactionOptionsDialog(
    BuildContext hostContext,
    Transaction transaction,
  ) {
    final theme = Theme.of(hostContext);
    showModalBottomSheet(
      context: hostContext,
      backgroundColor: Colors.transparent,
      builder: (sheetCtx) => Container(
        decoration: BoxDecoration(
          color: theme.colorScheme.surfaceContainerLow,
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
                    Navigator.pop(sheetCtx);
                    _showEditTransactionDialog(hostContext, transaction);
                  },
                ),
                ListTile(
                  leading: Icon(Icons.delete, color: theme.colorScheme.error),
                  title: Text(AppStrings.deleteTransaction),
                  onTap: () {
                    Navigator.pop(sheetCtx);
                    _showDeleteConfirmationDialog(hostContext, transaction);
                  },
                ),
                ListTile(
                  leading: const Icon(Icons.close),
                  title: Text(AppStrings.cancel),
                  onTap: () => Navigator.pop(sheetCtx),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  void _showDeleteConfirmationDialog(
    BuildContext hostContext,
    Transaction transaction,
  ) {
    final theme = Theme.of(hostContext);
    final category = _getCategoryById(transaction.categoryId);
    final messenger = ScaffoldMessenger.of(hostContext);

    showDialog(
      context: hostContext,
      builder: (dialogCtx) => AlertDialog(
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
                          _formatFullDate(hostContext, transaction.date),
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Text(
                    _formatCurrency(hostContext, transaction.amount),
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
            onPressed: () => Navigator.pop(dialogCtx),
            child: Text(AppStrings.cancel),
          ),
          FilledButton(
            onPressed: () {
              widget.onDeleteTransaction(transaction.id);
              Navigator.pop(dialogCtx);
              messenger.showSnackBar(
                SnackBar(
                  content: Text(AppStrings.transactionDeleted),
                  duration: const Duration(seconds: 2),
                ),
              );
            },
            style: FilledButton.styleFrom(
              backgroundColor: theme.colorScheme.error,
              foregroundColor: theme.colorScheme.onError,
            ),
            child: Text(AppStrings.delete),
          ),
        ],
      ),
    );
  }

  void _showEditTransactionDialog(
    BuildContext hostContext,
    Transaction transaction,
  ) {
    final amountController = TextEditingController(
      text: NumberFormat('#,##0', 'en_US').format(transaction.amount),
    );
    final noteController = TextEditingController(text: transaction.note);
    final displaySymbol = AppStrings.localizedCurrencySymbol(
      hostContext,
      widget.currency,
      widget.currencySymbol,
    );
    final messenger = ScaffoldMessenger.of(hostContext);

    String transactionType = transaction.isIncome ? 'income' : 'expense';
    Account selectedAccount = _getAccountById(transaction.accountId);
    Category selectedCategory = _getCategoryById(transaction.categoryId);
    DateTime selectedDate = transaction.date;
    final theme = Theme.of(hostContext);

    showModalBottomSheet(
      context: hostContext,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheetCtx) => StatefulBuilder(
        builder: (context, setDialogState) => Container(
          decoration: BoxDecoration(
            color: theme.colorScheme.surfaceContainerLow,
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
                SizedBox(
                  width: double.infinity,
                  child: SegmentedButton<String>(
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
                    ],
                    selected: {transactionType},
                    onSelectionChanged: (v) {
                      setDialogState(() {
                        transactionType = v.first;
                        selectedCategory = widget.categories.firstWhere(
                          (c) =>
                              c.isExpense != (transactionType == 'income') &&
                              c.name != 'Transfer',
                          orElse: () => widget.categories.first,
                        );
                      });
                    },
                  ),
                ),
                const SizedBox(height: 24),
                Material(
                  color: theme.colorScheme.surfaceContainerHigh,
                  borderRadius: BorderRadius.circular(20),
                  child: Padding(
                    padding: const EdgeInsets.all(20),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          AppStrings.amount,
                          style: theme.textTheme.labelLarge?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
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
                              color: theme.colorScheme.onSurface,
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
                    final selected = selectedAccount.id == acc.id;
                    return FilterChip(
                      selected: selected,
                      showCheckmark: false,
                      label: Text(acc.name),
                      avatar: Icon(acc.icon, size: 16, color: acc.color),
                      backgroundColor: Colors.transparent,
                      selectedColor: theme.colorScheme.primaryContainer,
                      side: BorderSide(
                        color: selected
                            ? Colors.transparent
                            : theme.colorScheme.outlineVariant,
                      ),
                      onSelected: (s) {
                        if (s) setDialogState(() => selectedAccount = acc);
                      },
                    );
                  }).toList(),
                ),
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
                        final selected = selectedCategory.id == cat.id;
                        return FilterChip(
                          selected: selected,
                          showCheckmark: false,
                          label: Text(cat.name),
                          avatar: Icon(cat.icon, size: 16, color: cat.color),
                          backgroundColor: Colors.transparent,
                          selectedColor: theme.colorScheme.primaryContainer,
                          side: BorderSide(
                            color: selected
                                ? Colors.transparent
                                : theme.colorScheme.outlineVariant,
                          ),
                          onSelected: (s) {
                            if (s) {
                              setDialogState(() => selectedCategory = cat);
                            }
                          },
                        );
                      })
                      .toList(),
                ),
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
                      color: theme.colorScheme.surfaceContainerHigh,
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          Icons.calendar_today,
                          color: theme.colorScheme.onSurfaceVariant,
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
                    fillColor: theme.colorScheme.surfaceContainerHigh,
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
                        onPressed: () => Navigator.pop(sheetCtx),
                        style: OutlinedButton.styleFrom(
                          padding: const EdgeInsets.symmetric(vertical: 16),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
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
                          if (amount == null || amount <= 0) return;

                          widget.onUpdateTransaction(
                            Transaction(
                              id: transaction.id,
                              amount: amount,
                              isIncome: transactionType == 'income',
                              date: selectedDate,
                              accountId: selectedAccount.id,
                              categoryId: selectedCategory.id,
                              note: noteController.text.trim(),
                            ),
                          );
                          Navigator.pop(sheetCtx);
                          messenger.showSnackBar(
                            SnackBar(
                              content: Text(AppStrings.transactionUpdated),
                              duration: const Duration(seconds: 2),
                            ),
                          );
                        },
                        style: FilledButton.styleFrom(
                          padding: const EdgeInsets.symmetric(vertical: 16),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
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

// ── Helper Data Classes ──────────────────────────────────────────────────────

class _CategoryAggregate {
  final double amount;
  final int count;

  const _CategoryAggregate({required this.amount, required this.count});
}

class _MonthHistoryEntry {
  final int year;
  final int month;
  final double totalSpent;
  final int transactionCount;

  const _MonthHistoryEntry({
    required this.year,
    required this.month,
    required this.totalSpent,
    required this.transactionCount,
  });
}

// ── Independent Sub-Screen 1: Month Details ──────────────────────────────────

class _MonthDetailsScreen extends StatelessWidget {
  final int year;
  final int month;
  final String monthLabel;
  final String monthNameOnly;
  final String currency;
  final String currencySymbol;
  final ValueNotifier<List<Transaction>> transactionsNotifier;
  final List<Category> categories;
  final Category Function(String) getCategoryById;
  final bool Function(Transaction) isTransferTransaction;
  final String Function(BuildContext, double, {String? forceSign}) formatCurrency;
  final void Function(Category, String) onOpenCategoryDetails;
  final void Function(bool, String) onOpenTypeTransactions;
  final VoidCallback onExportMonthPdf;

  const _MonthDetailsScreen({
    required this.year,
    required this.month,
    required this.monthLabel,
    required this.monthNameOnly,
    required this.currency,
    required this.currencySymbol,
    required this.transactionsNotifier,
    required this.categories,
    required this.getCategoryById,
    required this.isTransferTransaction,
    required this.formatCurrency,
    required this.onOpenCategoryDetails,
    required this.onOpenTypeTransactions,
    required this.onExportMonthPdf,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      backgroundColor: theme.colorScheme.surface,
      appBar: AppBar(
        title: Text(
          monthLabel,
          style: theme.textTheme.titleLarge?.copyWith(
            fontWeight: FontWeight.bold,
          ),
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.picture_as_pdf_rounded),
            tooltip: AppStrings.exportPdf,
            onPressed: onExportMonthPdf,
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: ValueListenableBuilder<List<Transaction>>(
        valueListenable: transactionsNotifier,
        builder: (context, allTransactions, _) {
          final monthTxs = allTransactions
              .where(
                (t) =>
                    !isTransferTransaction(t) &&
                    t.date.year == year &&
                    t.date.month == month,
              )
              .toList();

          if (monthTxs.isEmpty) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(32),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 72,
                      height: 72,
                      decoration: BoxDecoration(
                        color: theme.colorScheme.secondaryContainer.withOpacity(
                          0.55,
                        ),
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
                      AppStrings.format(AppStrings.noTransactionsInMonth, [
                        monthLabel,
                      ]),
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                      textAlign: TextAlign.center,
                    ),
                  ],
                ),
              ),
            );
          }

          final spent = monthTxs
              .where((t) => !t.isIncome)
              .fold(0.0, (s, t) => s + t.amount);
          final income = monthTxs
              .where((t) => t.isIncome)
              .fold(0.0, (s, t) => s + t.amount);
          final net = income - spent;
          final netColor = net > 0
              ? Colors.green
              : net < 0
              ? Colors.red
              : theme.colorScheme.onSurface;

          final breakdown = <String, _CategoryAggregate>{};
          for (final t in monthTxs.where((t) => !t.isIncome)) {
            final cur = breakdown[t.categoryId];
            breakdown[t.categoryId] = cur == null
                ? _CategoryAggregate(amount: t.amount, count: 1)
                : _CategoryAggregate(
                    amount: cur.amount + t.amount,
                    count: cur.count + 1,
                  );
          }
          final sortedCats = breakdown.entries.toList()
            ..sort((a, b) => b.value.amount.compareTo(a.value.amount));

          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
            children: [
              Row(
                children: [
                  Expanded(
                    child: _summaryTile(
                      theme,
                      icon: Icons.trending_down_rounded,
                      color: Colors.red,
                      label: AppStrings.spent,
                      value: formatCurrency(context, spent),
                      onTap: () => onOpenTypeTransactions(false, monthLabel),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _summaryTile(
                      theme,
                      icon: Icons.trending_up_rounded,
                      color: Colors.green,
                      label: AppStrings.income,
                      value: formatCurrency(context, income),
                      onTap: () => onOpenTypeTransactions(true, monthLabel),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Material(
                color: theme.colorScheme.secondaryContainer.withOpacity(0.55),
                borderRadius: BorderRadius.circular(16),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 13,
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(
                        child: Row(
                          children: [
                            Icon(
                              Icons.account_balance_wallet_outlined,
                              size: 18,
                              color: theme.colorScheme.onSurfaceVariant,
                            ),
                            const SizedBox(width: 8),
                            Flexible(
                              child: Text(
                                AppStrings.format(AppStrings.remainingFor, [
                                  monthNameOnly,
                                ]),
                                style: theme.textTheme.bodyMedium?.copyWith(
                                  color: theme.colorScheme.onSurfaceVariant,
                                  fontWeight: FontWeight.w600,
                                ),
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 12),
                      Text(
                        formatCurrency(
                          context,
                          net,
                          forceSign: net > 0 ? '+' : null,
                        ),
                        style: theme.textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w700,
                          color: netColor,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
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
              if (sortedCats.isEmpty)
                Material(
                  color: theme.colorScheme.secondaryContainer.withOpacity(0.4),
                  borderRadius: BorderRadius.circular(18),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      vertical: 24,
                      horizontal: 16,
                    ),
                    child: Center(
                      child: Text(
                        AppStrings.noExpensesInPeriod,
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ),
                  ),
                )
              else
                Material(
                  color: theme.colorScheme.secondaryContainer.withOpacity(0.55),
                  borderRadius: BorderRadius.circular(20),
                  clipBehavior: Clip.antiAlias,
                  child: Column(
                    children: sortedCats.asMap().entries.map((entry) {
                      final isLast = entry.key == sortedCats.length - 1;
                      final cat = getCategoryById(entry.value.key);
                      final agg = entry.value.value;
                      final pct = spent > 0 ? agg.amount / spent * 100 : 0.0;

                      return InkWell(
                        onTap: () => onOpenCategoryDetails(cat, monthLabel),
                        child: Padding(
                          padding: EdgeInsets.fromLTRB(
                            16,
                            14,
                            16,
                            isLast ? 16 : 12,
                          ),
                          child: Column(
                            children: [
                              Row(
                                children: [
                                  Container(
                                    width: 42,
                                    height: 42,
                                    decoration: BoxDecoration(
                                      color: cat.color.withOpacity(0.15),
                                      borderRadius: BorderRadius.circular(13),
                                    ),
                                    child: Icon(
                                      cat.icon,
                                      color: cat.color,
                                      size: 20,
                                    ),
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          cat.name,
                                          style: theme.textTheme.titleSmall
                                              ?.copyWith(
                                                fontWeight: FontWeight.w600,
                                              ),
                                        ),
                                        Text(
                                          '${pct.toStringAsFixed(1)}% • ${AppStrings.formatTransactionCount(context, agg.count)}',
                                          style: theme.textTheme.labelSmall
                                              ?.copyWith(
                                                color: theme
                                                    .colorScheme
                                                    .onSurfaceVariant,
                                              ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  Text(
                                    formatCurrency(context, agg.amount),
                                    style: theme.textTheme.titleSmall?.copyWith(
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  const SizedBox(width: 4),
                                  Icon(
                                    Icons.chevron_right,
                                    size: 18,
                                    color: theme.colorScheme.onSurfaceVariant,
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
                                  color: cat.color,
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    }).toList(),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }

  Widget _summaryTile(
    ThemeData theme, {
    required IconData icon,
    required Color color,
    required String label,
    required String value,
    required VoidCallback onTap,
  }) {
    return Material(
      color: theme.colorScheme.secondaryContainer.withOpacity(0.55),
      borderRadius: BorderRadius.circular(20),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: color.withOpacity(0.12),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(icon, color: color, size: 20),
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
                        color: color,
                      ),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ── Independent Sub-Screen 2: Category Details ───────────────────────────────

class _CategoryDetailsScreen extends StatelessWidget {
  final Category category;
  final String scopeLabel;
  final int? year;
  final int? month;
  final ValueNotifier<List<Transaction>> transactionsNotifier;
  final bool Function(Transaction) isTransferTransaction;
  final String Function(BuildContext, double, {String? forceSign}) formatCurrency;
  final String Function(BuildContext, DateTime) formatFullDate;
  final void Function(BuildContext, Transaction) onTransactionTap;

  const _CategoryDetailsScreen({
    required this.category,
    required this.scopeLabel,
    this.year,
    this.month,
    required this.transactionsNotifier,
    required this.isTransferTransaction,
    required this.formatCurrency,
    required this.formatFullDate,
    required this.onTransactionTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      backgroundColor: theme.colorScheme.surface,
      appBar: AppBar(
        title: Text(
          category.name,
          style: theme.textTheme.titleLarge?.copyWith(
            fontWeight: FontWeight.bold,
          ),
        ),
      ),
      body: ValueListenableBuilder<List<Transaction>>(
        valueListenable: transactionsNotifier,
        builder: (context, allTransactions, _) {
          final items =
              allTransactions.where((t) {
                if (isTransferTransaction(t)) return false;
                if (t.categoryId != category.id) return false;
                if (year != null && month != null) {
                  return t.date.year == year && t.date.month == month;
                }
                return true;
              }).toList()..sort((a, b) => b.date.compareTo(a.date));

          final total = items.fold(0.0, (s, t) => s + t.amount);

          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
            children: [
              Material(
                color: category.color.withOpacity(0.12),
                borderRadius: BorderRadius.circular(22),
                child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: Row(
                    children: [
                      Container(
                        width: 52,
                        height: 52,
                        decoration: BoxDecoration(
                          color: category.color.withOpacity(0.18),
                          borderRadius: BorderRadius.circular(16),
                        ),
                        child: Icon(
                          category.icon,
                          color: category.color,
                          size: 26,
                        ),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '$scopeLabel • ${AppStrings.formatTransactionCount(context, items.length)}',
                              style: theme.textTheme.labelMedium?.copyWith(
                                color: theme.colorScheme.onSurfaceVariant,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              formatCurrency(context, total),
                              style: theme.textTheme.headlineSmall?.copyWith(
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 16),
              if (items.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 48),
                  child: Center(
                    child: Text(
                      AppStrings.noTransactionsInPeriod,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                )
              else
                ...items.map((tx) {
                  final dateText = formatFullDate(context, tx.date);
                  final hasNote = tx.note.trim().isNotEmpty;

                  return Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Material(
                      color: theme.colorScheme.secondaryContainer.withOpacity(
                        0.55,
                      ),
                      borderRadius: BorderRadius.circular(18),
                      clipBehavior: Clip.antiAlias,
                      child: InkWell(
                        onTap: () => onTransactionTap(context, tx),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 14,
                          ),
                          child: Row(
                            children: [
                              Container(
                                width: 42,
                                height: 42,
                                decoration: BoxDecoration(
                                  color: category.color.withOpacity(0.15),
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: Icon(
                                  category.icon,
                                  color: category.color,
                                  size: 20,
                                ),
                              ),
                              const SizedBox(width: 14),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      dateText,
                                      style: theme.textTheme.titleSmall
                                          ?.copyWith(
                                            fontWeight: FontWeight.w600,
                                          ),
                                    ),
                                    if (hasNote) ...[
                                      const SizedBox(height: 2),
                                      Text(
                                        tx.note.trim(),
                                        style: theme.textTheme.bodySmall
                                            ?.copyWith(
                                              color: theme
                                                  .colorScheme
                                                  .onSurfaceVariant,
                                            ),
                                        maxLines: 2,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ],
                                  ],
                                ),
                              ),
                              const SizedBox(width: 12),
                              Text(
                                formatCurrency(
                                  context,
                                  tx.amount,
                                  forceSign: tx.isIncome ? '+' : '-',
                                ),
                                style: theme.textTheme.titleMedium?.copyWith(
                                  fontWeight: FontWeight.w700,
                                  color: tx.isIncome
                                      ? Colors.green
                                      : Colors.red,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  );
                }),
            ],
          );
        },
      ),
    );
  }
}

// ── Independent Sub-Screen 3: Expense or Income Transactions List ────────────

class _TypeTransactionsScreen extends StatelessWidget {
  final bool isIncome;
  final String scopeLabel;
  final int? year;
  final int? month;
  final ValueNotifier<List<Transaction>> transactionsNotifier;
  final Category Function(String) getCategoryById;
  final bool Function(Transaction) isTransferTransaction;
  final String Function(BuildContext, double, {String? forceSign}) formatCurrency;
  final String Function(BuildContext, DateTime) formatFullDate;
  final void Function(BuildContext, Transaction) onTransactionTap;

  const _TypeTransactionsScreen({
    required this.isIncome,
    required this.scopeLabel,
    this.year,
    this.month,
    required this.transactionsNotifier,
    required this.getCategoryById,
    required this.isTransferTransaction,
    required this.formatCurrency,
    required this.formatFullDate,
    required this.onTransactionTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final accentColor = isIncome ? Colors.green : Colors.red;
    final screenTitle = isIncome ? AppStrings.income : AppStrings.expenses;

    return Scaffold(
      backgroundColor: theme.colorScheme.surface,
      appBar: AppBar(
        title: Text(
          screenTitle,
          style: theme.textTheme.titleLarge?.copyWith(
            fontWeight: FontWeight.bold,
          ),
        ),
      ),
      body: ValueListenableBuilder<List<Transaction>>(
        valueListenable: transactionsNotifier,
        builder: (context, allTransactions, _) {
          final items =
              allTransactions.where((t) {
                if (isTransferTransaction(t)) return false;
                if (t.isIncome != isIncome) return false;
                if (year != null && month != null) {
                  return t.date.year == year && t.date.month == month;
                }
                return true;
              }).toList()..sort((a, b) => b.date.compareTo(a.date));

          final total = items.fold(0.0, (s, t) => s + t.amount);

          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
            children: [
              Material(
                color: accentColor.withOpacity(0.1),
                borderRadius: BorderRadius.circular(22),
                child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: Row(
                    children: [
                      Container(
                        width: 52,
                        height: 52,
                        decoration: BoxDecoration(
                          color: accentColor.withOpacity(0.15),
                          borderRadius: BorderRadius.circular(16),
                        ),
                        child: Icon(
                          isIncome
                              ? Icons.trending_up_rounded
                              : Icons.trending_down_rounded,
                          color: accentColor,
                          size: 26,
                        ),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '$scopeLabel • ${AppStrings.formatTransactionCount(context, items.length)}',
                              style: theme.textTheme.labelMedium?.copyWith(
                                color: theme.colorScheme.onSurfaceVariant,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              formatCurrency(context, total),
                              style: theme.textTheme.headlineSmall?.copyWith(
                                fontWeight: FontWeight.bold,
                                color: accentColor,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 16),
              if (items.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 48),
                  child: Center(
                    child: Text(
                      AppStrings.noTransactionsInPeriod,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                )
              else
                ...items.map((tx) {
                  final cat = getCategoryById(tx.categoryId);
                  final dateText = formatFullDate(context, tx.date);
                  final hasNote = tx.note.trim().isNotEmpty;

                  return Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Material(
                      color: theme.colorScheme.secondaryContainer.withOpacity(
                        0.55,
                      ),
                      borderRadius: BorderRadius.circular(18),
                      clipBehavior: Clip.antiAlias,
                      child: InkWell(
                        onTap: () => onTransactionTap(context, tx),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 14,
                          ),
                          child: Row(
                            children: [
                              Container(
                                width: 44,
                                height: 44,
                                decoration: BoxDecoration(
                                  color: cat.color.withOpacity(0.15),
                                  borderRadius: BorderRadius.circular(13),
                                ),
                                child: Icon(
                                  cat.icon,
                                  color: cat.color,
                                  size: 20,
                                ),
                              ),
                              const SizedBox(width: 14),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      cat.name,
                                      style: theme.textTheme.titleMedium
                                          ?.copyWith(
                                            fontWeight: FontWeight.w600,
                                          ),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      hasNote
                                          ? '$dateText • ${tx.note.trim()}'
                                          : dateText,
                                      style: theme.textTheme.labelSmall
                                          ?.copyWith(
                                            color: theme
                                                .colorScheme
                                                .onSurfaceVariant,
                                          ),
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 12),
                              Text(
                                formatCurrency(
                                  context,
                                  tx.amount,
                                  forceSign: tx.isIncome ? '+' : '-',
                                ),
                                style: theme.textTheme.titleMedium?.copyWith(
                                  fontWeight: FontWeight.w700,
                                  color: accentColor,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  );
                }),
            ],
          );
        },
      ),
    );
  }
}
