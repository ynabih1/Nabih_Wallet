import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart' hide TextDirection;
import 'package:material_symbols_icons/symbols.dart';
import 'package:wallet/constants/app_strings.dart';
import 'package:wallet/helper/pdf_exporter.dart';
import 'package:wallet/model.dart';
import 'package:wallet/theme/app_theme.dart';
import 'package:wallet/utils/input_formatters.dart';

class TransactionsTab extends StatefulWidget {
  final String currency;
  final String currencySymbol;
  final List<Transaction> transactions;
  final List<Category> categories;
  final Function(String) onDeleteTransaction;
  final Function(Transaction) onUpdateTransaction;
  final VoidCallback? onAddTransactionPressed;

  const TransactionsTab({
    super.key,
    required this.currency,
    required this.currencySymbol,
    required this.transactions,
    required this.categories,
    required this.onDeleteTransaction,
    required this.onUpdateTransaction,
    this.onAddTransactionPressed,
  });

  @override
  TransactionsTabState createState() => TransactionsTabState();
}

class TransactionsTabState extends State<TransactionsTab> {
  String _selectedPeriod = 'week';
  bool _showAllCategories = false;

  static const _arabicWeekdays = [
    'إثنين',
    'ثلاثاء',
    'أربعاء',
    'خميس',
    'جمعة',
    'سبت',
    'أحد',
  ];

  static const _englishWeekdays = [
    'Mon',
    'Tue',
    'Wed',
    'Thu',
    'Fri',
    'Sat',
    'Sun',
  ];

  Category _getCategoryById(String categoryId) {
    return widget.categories.firstWhere(
      (c) => c.id == categoryId,
      orElse: () => Category(
        id: 'unknown',
        name: AppStrings.unknownCategory,
        icon: Symbols.help_rounded,
        color: AppTheme.categoryGrey,
        isExpense: true,
      ),
    );
  }

  bool _isTransferTransaction(Transaction transaction) {
    if (transaction.isLegacyTransfer) return true;
    final cat = widget.categories
        .where((c) => c.id == transaction.categoryId)
        .firstOrNull;
    return cat != null && cat.name.trim().toLowerCase() == 'transfer';
  }

  List<Transaction> get _visibleTransactions =>
      widget.transactions.where((t) => !_isTransferTransaction(t)).toList();

  List<Transaction> _getFilteredTransactions(DateTime now) {
    final visible = _visibleTransactions;
    if (_selectedPeriod == 'week') {
      final todayStart = DateTime(now.year, now.month, now.day);
      final weekStart = todayStart.subtract(const Duration(days: 6));
      return visible.where((t) {
        final d = DateTime(t.date.year, t.date.month, t.date.day);
        return !d.isBefore(weekStart) && !d.isAfter(todayStart);
      }).toList()
        ..sort((a, b) => b.date.compareTo(a.date));
    }
    if (_selectedPeriod == 'month') {
      return visible
          .where((t) => t.date.year == now.year && t.date.month == now.month)
          .toList()
        ..sort((a, b) => b.date.compareTo(a.date));
    }
    return visible.toList()..sort((a, b) => b.date.compareTo(a.date));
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

  String _weekdayShort(BuildContext context, int weekday) {
    final idx = (weekday - 1).clamp(0, 6);
    return AppStrings.isArabic(context)
        ? _arabicWeekdays[idx]
        : _englishWeekdays[idx];
  }

  IconData _chevronIcon(BuildContext context) {
    return Directionality.of(context) == TextDirection.rtl
        ? Symbols.chevron_left_rounded
        : Symbols.chevron_right_rounded;
  }

  // Called from HomeScreen SliverAppBar PDF icon button
  void openPdfExportSheet() {
    final hostContext = context;
    final theme = Theme.of(hostContext);
    final colorScheme = theme.colorScheme;
    final appColors = AppColors.of(hostContext);
    final isArabic = AppStrings.isArabic(hostContext);
    final displaySymbol = AppStrings.localizedCurrencySymbol(
      hostContext,
      widget.currency,
      widget.currencySymbol,
    );
    final messenger = ScaffoldMessenger.of(hostContext);

    final availableMonths =
        PdfExpenseExporter.getAvailableMonths(_visibleTransactions);
    PdfExportScope selectedScope = PdfExportScope.selectedMonth;
    DateTime selectedMonth = availableMonths.isNotEmpty
        ? availableMonths.first
        : DateTime(DateTime.now().year, DateTime.now().month);
    bool isExporting = false;

    showModalBottomSheet(
      context: hostContext,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheetCtx) => StatefulBuilder(
        builder: (context, setModalState) {
          Future<void> runExport({required bool saveToFile}) async {
            final currentVisible = _visibleTransactions;
            final scopedList = selectedScope == PdfExportScope.selectedMonth
                ? currentVisible
                    .where(
                      (t) =>
                          t.date.year == selectedMonth.year &&
                          t.date.month == selectedMonth.month,
                    )
                    .toList()
                : currentVisible;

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

              if (selectedScope == PdfExportScope.selectedMonth) {
                final report = PdfExpenseExporter.buildMonthReport(
                  year: selectedMonth.year,
                  month: selectedMonth.month,
                  transactions: widget.transactions,
                  categories: widget.categories,
                  isArabic: isArabic,
                );
                pdfBytes = await PdfExpenseExporter.generateSingleMonthPdf(
                  report: report,
                  currencySymbol: displaySymbol,
                  isArabic: isArabic,
                );
                final mm = selectedMonth.month.toString().padLeft(2, '0');
                fileName =
                    'nabih_wallet_report_${selectedMonth.year}_$mm.pdf';
              } else {
                final reports = PdfExpenseExporter.buildAllMonthsReports(
                  transactions: widget.transactions,
                  categories: widget.categories,
                  isArabic: isArabic,
                );
                if (reports.isEmpty) {
                  if (sheetCtx.mounted) Navigator.pop(sheetCtx);
                  messenger.showSnackBar(
                    SnackBar(content: Text(AppStrings.noExpensesToExport)),
                  );
                  return;
                }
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
                    SnackBar(content: Text(AppStrings.pdfSavedSuccess)),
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
                ),
              );
            }
          }

          return Container(
            decoration: BoxDecoration(
              color: colorScheme.surface,
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(28),
              ),
            ),
            child: SafeArea(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(22, 16, 22, 28),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Center(
                      child: Container(
                        width: 34,
                        height: 4,
                        margin: const EdgeInsets.only(bottom: 18),
                        decoration: BoxDecoration(
                          color: colorScheme.onSurfaceVariant.withOpacity(0.35),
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
                            color: appColors.expense.withOpacity(0.15),
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: Icon(
                            Symbols.picture_as_pdf_rounded,
                            color: appColors.expense,
                            size: 24,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            AppStrings.exportExpenseReport,
                            style: theme.textTheme.titleLarge?.copyWith(
                              fontSize: 18,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 20),
                    Text(
                      AppStrings.exportScope,
                      style: theme.textTheme.labelMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                        color: colorScheme.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: 8),
                    SizedBox(
                      width: double.infinity,
                      child: SegmentedButton<PdfExportScope>(
                        showSelectedIcon: false,
                        segments: [
                          ButtonSegment(
                            value: PdfExportScope.selectedMonth,
                            label: Text(AppStrings.selectedMonth),
                            icon: const Icon(
                              Symbols.calendar_month_rounded,
                              size: 16,
                            ),
                          ),
                          ButtonSegment(
                            value: PdfExportScope.allMonths,
                            label: Text(AppStrings.allMonths),
                            icon: const Icon(
                              Symbols.date_range_rounded,
                              size: 16,
                            ),
                          ),
                        ],
                        selected: {selectedScope},
                        onSelectionChanged: (v) {
                          setModalState(() => selectedScope = v.first);
                        },
                      ),
                    ),
                    if (selectedScope == PdfExportScope.selectedMonth) ...[
                      const SizedBox(height: 16),
                      Text(
                        AppStrings.selectMonth,
                        style: theme.textTheme.labelMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                          color: colorScheme.onSurfaceVariant,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: availableMonths.map((monthDate) {
                          final isSelected =
                              selectedMonth.year == monthDate.year &&
                                  selectedMonth.month == monthDate.month;
                          return ChoiceChip(
                            selected: isSelected,
                            showCheckmark: false,
                            label: Text(
                              AppStrings.formatMonthLabel(
                                context,
                                monthDate.year,
                                monthDate.month,
                              ),
                            ),
                            backgroundColor: Colors.transparent,
                            selectedColor: appColors.secondaryContainerSolid,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(10),
                            ),
                            side: isSelected
                                ? BorderSide.none
                                : BorderSide(color: colorScheme.outlineVariant),
                            onSelected: (_) {
                              setModalState(() => selectedMonth = monthDate);
                            },
                          );
                        }).toList(),
                      ),
                    ],
                    const SizedBox(height: 22),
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
                              icon: const Icon(
                                Symbols.download_rounded,
                                size: 18,
                              ),
                              label: Text(AppStrings.savePdf),
                              style: OutlinedButton.styleFrom(
                                padding: const EdgeInsets.symmetric(
                                  vertical: 14,
                                ),
                                side: BorderSide(color: colorScheme.outline),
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
                              icon: const Icon(Symbols.share_rounded, size: 18),
                              label: Text(AppStrings.sharePdf),
                              style: FilledButton.styleFrom(
                                backgroundColor: colorScheme.primary,
                                foregroundColor: colorScheme.onPrimary,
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
    final colorScheme = theme.colorScheme;
    final now = DateTime.now();
    final filtered = _getFilteredTransactions(now);

    final income = filtered
        .where((t) => t.isIncome)
        .fold(0.0, (sum, t) => sum + t.amount);
    final spent = filtered
        .where((t) => !t.isIncome)
        .fold(0.0, (sum, t) => sum + t.amount);
    final remaining = income - spent;

    final categoryTotals = <String, double>{};
    for (final tx in filtered.where((t) => !t.isIncome)) {
      categoryTotals[tx.categoryId] =
          (categoryTotals[tx.categoryId] ?? 0) + tx.amount;
    }
    final sortedCategories = categoryTotals.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));

    final dayGroups = _groupTransactionsByDay(filtered);
    final bottomClearance = 176.0 + MediaQuery.of(context).padding.bottom;

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
      children: [
        // 1. Period SegmentedButton (height 40)
        SizedBox(
          height: 40,
          width: double.infinity,
          child: SegmentedButton<String>(
            showSelectedIcon: false,
            style: ButtonStyle(
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              visualDensity: VisualDensity.compact,
              padding: WidgetStateProperty.all(
                const EdgeInsets.symmetric(horizontal: 8),
              ),
            ),
            segments: [
              ButtonSegment(
                value: 'week',
                label: Text(AppStrings.week),
                icon: const Icon(Symbols.calendar_view_week_rounded, size: 16),
              ),
              ButtonSegment(
                value: 'month',
                label: Text(AppStrings.month),
                icon: const Icon(Symbols.calendar_month_rounded, size: 16),
              ),
              ButtonSegment(
                value: 'all',
                label: Text(AppStrings.allTime),
                icon: const Icon(Symbols.calendar_today_rounded, size: 16),
              ),
            ],
            selected: {_selectedPeriod},
            onSelectionChanged: (v) {
              setState(() {
                _selectedPeriod = v.first;
                _showAllCategories = false;
              });
            },
          ),
        ),
        const SizedBox(height: 14),

        if (filtered.isEmpty)
          _buildEmptyState(context, theme)
        else ...[
          // 2. Unified 3-column Summary Card
          _buildSummaryCard(
            context,
            theme,
            income: income,
            spent: spent,
            remaining: remaining,
          ),

          // 3. Weekly Trend Chart (only in week mode)
          if (_selectedPeriod == 'week') ...[
            const SizedBox(height: 20),
            Padding(
              padding: const EdgeInsetsDirectional.only(start: 4, bottom: 10),
              child: Text(
                AppStrings.weeklyTrend,
                style: TextStyle(
                  fontFamily: AppTypography.textFamily,
                  fontSize: 15,
                  fontWeight: FontWeight.w800,
                  color: colorScheme.onSurface,
                ),
              ),
            ),
            _buildWeeklyTrendCard(context, theme, filtered, now),
          ],

          // 4. Flat Top Categories Section (top 4 + View All toggle)
          if (sortedCategories.isNotEmpty) ...[
            const SizedBox(height: 22),
            _buildFlatTopCategories(
              context,
              theme,
              sortedCategories: sortedCategories,
              totalSpent: spent,
            ),
          ],

          // 5. Transactions Header
          const SizedBox(height: 22),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  AppStrings.transactions,
                  style: AppTypography.sectionTitle(colorScheme.onSurface),
                ),
                Text(
                  AppStrings.formatTransactionCount(context, filtered.length),
                  style: AppTypography.numeric(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 6),

          // 6. Day-Grouped Transactions Containers
          ...dayGroups.map(
            (group) => _buildDayGroup(context, theme, group, now),
          ),
        ],

        SizedBox(height: bottomClearance),
      ],
    );
  }

  Widget _buildSummaryCard(
    BuildContext context,
    ThemeData theme, {
    required double income,
    required double spent,
    required double remaining,
  }) {
    final colorScheme = theme.colorScheme;
    final appColors = AppColors.of(context);
    final remainingColor = remaining < 0
        ? appColors.expense
        : (remaining > 0 ? appColors.income : colorScheme.onSurface);

    Widget columnItem(String label, String value, Color valueColor) {
      return Expanded(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontFamily: AppTypography.textFamily,
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  color: colorScheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 6),
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  value,
                  maxLines: 1,
                  style: AppTypography.numeric(
                    fontSize: 17,
                    fontWeight: FontWeight.w700,
                    color: valueColor,
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    }

    Widget verticalRule() => Container(
          width: 1,
          margin: const EdgeInsets.symmetric(vertical: 4),
          color: colorScheme.outlineVariant.withOpacity(0.55),
        );

    return Material(
      color: colorScheme.secondaryContainer,
      borderRadius: BorderRadius.circular(20),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 16),
        child: IntrinsicHeight(
          child: Row(
            children: [
              columnItem(
                AppStrings.income,
                _formatCurrency(context, income),
                appColors.income,
              ),
              verticalRule(),
              columnItem(
                AppStrings.spent,
                _formatCurrency(context, spent),
                appColors.expense,
              ),
              verticalRule(),
              columnItem(
                AppStrings.remaining,
                _formatCurrency(context, remaining),
                remainingColor,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildWeeklyTrendCard(
    BuildContext context,
    ThemeData theme,
    List<Transaction> periodTransactions,
    DateTime now,
  ) {
    final colorScheme = theme.colorScheme;
    final appColors = AppColors.of(context);
    final todayStart = DateTime(now.year, now.month, now.day);

    final bars = <_DayBarData>[];
    double maxVal = 0;

    for (int i = 6; i >= 0; i--) {
      final day = todayStart.subtract(Duration(days: i));
      double inc = 0;
      double exp = 0;
      for (final tx in periodTransactions) {
        if (tx.date.year == day.year &&
            tx.date.month == day.month &&
            tx.date.day == day.day) {
          if (tx.isIncome) {
            inc += tx.amount;
          } else {
            exp += tx.amount;
          }
        }
      }
      if (inc > maxVal) maxVal = inc;
      if (exp > maxVal) maxVal = exp;
      bars.add(
        _DayBarData(
          label: _weekdayShort(context, day.weekday),
          income: inc,
          expense: exp,
        ),
      );
    }

    const double maxBarHeight = 112;

    return Material(
      color: colorScheme.secondaryContainer,
      borderRadius: BorderRadius.circular(20),
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          children: [
            SizedBox(
              height: 142,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: bars.map((bar) {
                  final incH = maxVal > 0
                      ? (bar.income / maxVal * maxBarHeight)
                          .clamp(4.0, maxBarHeight)
                      : 4.0;
                  final expH = maxVal > 0
                      ? (bar.expense / maxVal * maxBarHeight)
                          .clamp(4.0, maxBarHeight)
                      : 4.0;

                  return Expanded(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 3),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: [
                          SizedBox(
                            height: maxBarHeight,
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.end,
                              children: [
                                Expanded(
                                  child: Container(
                                    height: incH,
                                    decoration: BoxDecoration(
                                      color: appColors.income.withOpacity(0.75),
                                      borderRadius: BorderRadius.circular(4),
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 2),
                                Expanded(
                                  child: Container(
                                    height: expH,
                                    decoration: BoxDecoration(
                                      color:
                                          appColors.expense.withOpacity(0.75),
                                      borderRadius: BorderRadius.circular(4),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            bar.label,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontFamily: AppTypography.textFamily,
                              fontSize: 10,
                              fontWeight: FontWeight.w700,
                              color: colorScheme.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                }).toList(),
              ),
            ),
            const SizedBox(height: 12),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                _legendItem(
                  color: appColors.income.withOpacity(0.75),
                  label: AppStrings.income,
                  textColor: colorScheme.onSurfaceVariant,
                ),
                const SizedBox(width: 20),
                _legendItem(
                  color: appColors.expense.withOpacity(0.75),
                  label: AppStrings.expenses,
                  textColor: colorScheme.onSurfaceVariant,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _legendItem({
    required Color color,
    required String label,
    required Color textColor,
  }) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 10,
          height: 10,
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(3),
          ),
        ),
        const SizedBox(width: 6),
        Text(
          label,
          style: TextStyle(
            fontFamily: AppTypography.textFamily,
            fontSize: 11,
            fontWeight: FontWeight.w600,
            color: textColor,
          ),
        ),
      ],
    );
  }

  Widget _buildFlatTopCategories(
    BuildContext context,
    ThemeData theme, {
    required List<MapEntry<String, double>> sortedCategories,
    required double totalSpent,
  }) {
    final colorScheme = theme.colorScheme;
    final hasMore = sortedCategories.length > 4;
    final visibleList = _showAllCategories || !hasMore
        ? sortedCategories
        : sortedCategories.take(4).toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsetsDirectional.only(start: 4, bottom: 12),
          child: Text(
            AppStrings.topCategories,
            style: TextStyle(
              fontFamily: AppTypography.textFamily,
              fontSize: 15,
              fontWeight: FontWeight.w800,
              color: colorScheme.onSurface,
            ),
          ),
        ),
        ...visibleList.asMap().entries.map((entry) {
          final isLast = entry.key == visibleList.length - 1;
          final cat = _getCategoryById(entry.value.key);
          final amount = entry.value.value;
          final pct = totalSpent > 0 ? (amount / totalSpent) * 100.0 : 0.0;

          return Padding(
            padding: EdgeInsets.only(bottom: isLast ? 0 : 14),
            child: Column(
              children: [
                Row(
                  children: [
                    Container(
                      width: 36,
                      height: 36,
                      decoration: BoxDecoration(
                        color: cat.color.withAlpha(0x24),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Icon(cat.icon, color: cat.color, size: 18),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            cat.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontFamily: AppTypography.textFamily,
                              fontSize: 14,
                              fontWeight: FontWeight.w700,
                              color: colorScheme.onSurface,
                            ),
                          ),
                          Text(
                            '${pct.toStringAsFixed(1)}%',
                            style: AppTypography.numeric(
                              fontSize: 11,
                              fontWeight: FontWeight.w500,
                              color: colorScheme.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      _formatCurrency(context, amount),
                      style: AppTypography.numeric(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: colorScheme.onSurface,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                ClipRRect(
                  borderRadius: BorderRadius.circular(4),
                  child: LinearProgressIndicator(
                    value: (pct / 100.0).clamp(0.0, 1.0),
                    minHeight: 4,
                    backgroundColor: colorScheme.surfaceContainerHighest,
                    color: cat.color,
                  ),
                ),
              ],
            ),
          );
        }),
        if (hasMore) ...[
          const SizedBox(height: 6),
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: TextButton(
              onPressed: () {
                setState(() => _showAllCategories = !_showAllCategories);
              },
              style: TextButton.styleFrom(
                visualDensity: VisualDensity.compact,
                padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
              ),
              child: Text(
                _showAllCategories
                    ? AppStrings.showLess
                    : AppStrings.format(AppStrings.viewAllCount, [
                        sortedCategories.length.toString(),
                      ]),
                style: TextStyle(
                  fontFamily: AppTypography.textFamily,
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: colorScheme.primary,
                ),
              ),
            ),
          ),
        ],
      ],
    );
  }

  List<_DayTransactionsGroup> _groupTransactionsByDay(
    List<Transaction> sortedList,
  ) {
    final map = <DateTime, List<Transaction>>{};
    for (final tx in sortedList) {
      final key = DateTime(tx.date.year, tx.date.month, tx.date.day);
      map.putIfAbsent(key, () => []).add(tx);
    }
    final keys = map.keys.toList()..sort((a, b) => b.compareTo(a));
    return keys
        .map((day) => _DayTransactionsGroup(day: day, transactions: map[day]!))
        .toList();
  }

  Widget _buildDayGroup(
    BuildContext context,
    ThemeData theme,
    _DayTransactionsGroup group,
    DateTime now,
  ) {
    final colorScheme = theme.colorScheme;
    final appColors = AppColors.of(context);

    final dayNet = group.transactions.fold<double>(
      0.0,
      (sum, t) => sum + (t.isIncome ? t.amount : -t.amount),
    );
    final dayTotalColor = dayNet > 0
        ? appColors.income
        : (dayNet < 0 ? appColors.expense : colorScheme.onSurfaceVariant);

    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 0, 4, 8),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  AppStrings.formatDayHeader(context, group.day, now),
                  style: AppTypography.numeric(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: colorScheme.onSurfaceVariant,
                  ),
                ),
                Text(
                  _formatCurrency(
                    context,
                    dayNet,
                    forceSign: dayNet > 0 ? '+' : null,
                  ),
                  style: AppTypography.numeric(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: dayTotalColor,
                  ),
                ),
              ],
            ),
          ),
          Material(
            color: colorScheme.secondaryContainer,
            borderRadius: BorderRadius.circular(20),
            clipBehavior: Clip.antiAlias,
            child: Column(
              children: group.transactions.asMap().entries.map((entry) {
                final isLast = entry.key == group.transactions.length - 1;
                final tx = entry.value;
                return Column(
                  children: [
                    _buildTransactionRow(context, theme, tx),
                    if (!isLast)
                      Divider(
                        height: 1,
                        thickness: 1,
                        indent: 72,
                        endIndent: 16,
                        color: colorScheme.outlineVariant.withOpacity(0.4),
                      ),
                  ],
                );
              }).toList(),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTransactionRow(
    BuildContext context,
    ThemeData theme,
    Transaction tx,
  ) {
    final colorScheme = theme.colorScheme;
    final appColors = AppColors.of(context);
    final category = _getCategoryById(tx.categoryId);
    final note = tx.note.trim();
    final hasMeaningfulTime = tx.date.hour != 0 || tx.date.minute != 0;
    final secondaryText = note.isNotEmpty
        ? note
        : (hasMeaningfulTime
            ? AppStrings.formatTime(context, tx.date)
            : AppStrings.formatShortDate(context, tx.date));

    return InkWell(
      onTap: () => _showTransactionOptionsDialog(context, tx),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 64),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          child: Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: category.color.withAlpha(0x24),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(category.icon, color: category.color, size: 21),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      category.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTypography.cardTitle(colorScheme.onSurface),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      secondaryText,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTypography.numeric(
                        fontSize: 11,
                        fontWeight: FontWeight.w500,
                        color: colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              Text(
                _formatCurrency(
                  context,
                  tx.amount,
                  forceSign: tx.isIncome ? '+' : '-',
                ),
                style: AppTypography.numeric(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                  color: tx.isIncome ? appColors.income : appColors.expense,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildEmptyState(BuildContext context, ThemeData theme) {
    final colorScheme = theme.colorScheme;
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 56, horizontal: 20),
        child: Column(
          children: [
            Container(
              width: 76,
              height: 76,
              decoration: BoxDecoration(
                color: colorScheme.secondaryContainer,
                borderRadius: BorderRadius.circular(24),
              ),
              child: Icon(
                Symbols.receipt_long_rounded,
                size: 36,
                color: colorScheme.onSecondaryContainer,
              ),
            ),
            const SizedBox(height: 16),
            Text(
              AppStrings.noTransactionsInPeriod,
              style: theme.textTheme.titleMedium?.copyWith(
                color: colorScheme.onSurface,
                fontWeight: FontWeight.w700,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 6),
            Text(
              AppStrings.noTransactionsHint,
              style: theme.textTheme.bodySmall?.copyWith(
                color: colorScheme.onSurfaceVariant,
              ),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }

  // ── Transaction Edit & Delete Modals ───────────────────────────────────────

  void _showTransactionOptionsDialog(
    BuildContext hostContext,
    Transaction transaction,
  ) {
    final colorScheme = Theme.of(hostContext).colorScheme;
    showModalBottomSheet(
      context: hostContext,
      backgroundColor: Colors.transparent,
      builder: (sheetCtx) => Container(
        decoration: BoxDecoration(
          color: colorScheme.surface,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
        ),
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 34,
                  height: 4,
                  margin: const EdgeInsets.only(bottom: 18),
                  decoration: BoxDecoration(
                    color: colorScheme.onSurfaceVariant.withOpacity(0.35),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
                ListTile(
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                  leading: Icon(
                    Symbols.edit_rounded,
                    color: colorScheme.primary,
                  ),
                  title: Text(AppStrings.editTransaction),
                  onTap: () {
                    Navigator.pop(sheetCtx);
                    _showEditTransactionDialog(hostContext, transaction);
                  },
                ),
                ListTile(
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                  leading: Icon(
                    Symbols.delete_rounded,
                    color: colorScheme.error,
                  ),
                  title: Text(
                    AppStrings.deleteTransaction,
                    style: TextStyle(color: colorScheme.error),
                  ),
                  onTap: () {
                    Navigator.pop(sheetCtx);
                    _showDeleteConfirmationDialog(hostContext, transaction);
                  },
                ),
                ListTile(
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                  leading: const Icon(Symbols.close_rounded),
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
    final colorScheme = theme.colorScheme;
    final appColors = AppColors.of(hostContext);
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
                color: colorScheme.secondaryContainer,
                borderRadius: BorderRadius.circular(14),
              ),
              child: Row(
                children: [
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: category.color.withAlpha(0x24),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Icon(category.icon, color: category.color, size: 20),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          category.name,
                          style: AppTypography.cardTitle(colorScheme.onSurface),
                        ),
                        Text(
                          AppStrings.formatFullDate(
                            hostContext,
                            transaction.date,
                          ),
                          style: AppTypography.numeric(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w500,
                            color: colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Text(
                    _formatCurrency(hostContext, transaction.amount),
                    style: AppTypography.numeric(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: transaction.isIncome
                          ? appColors.income
                          : appColors.expense,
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
              backgroundColor: colorScheme.error,
              foregroundColor: colorScheme.onError,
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
    final availableCategories = widget.categories
        .where((c) => c.name.trim().toLowerCase() != 'transfer')
        .toList();
    if (availableCategories.isEmpty) return;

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

    bool isIncome = transaction.isIncome;
    Category selectedCategory = _getCategoryById(transaction.categoryId);
    DateTime selectedDate = transaction.date;
    final theme = Theme.of(hostContext);
    final colorScheme = theme.colorScheme;
    final appColors = AppColors.of(hostContext);

    showModalBottomSheet(
      context: hostContext,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheetCtx) => StatefulBuilder(
        builder: (context, setDialogState) {
          final filteredCats = availableCategories
              .where((c) => c.isExpense != isIncome)
              .toList();
          if (filteredCats.isNotEmpty &&
              !filteredCats.any((c) => c.id == selectedCategory.id)) {
            selectedCategory = filteredCats.first;
          }

          return Container(
            decoration: BoxDecoration(
              color: colorScheme.surface,
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(28),
              ),
            ),
            padding: EdgeInsets.only(
              bottom: MediaQuery.of(context).viewInsets.bottom,
            ),
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(22, 16, 22, 28),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Center(
                    child: Container(
                      width: 34,
                      height: 4,
                      margin: const EdgeInsets.only(bottom: 18),
                      decoration: BoxDecoration(
                        color: colorScheme.onSurfaceVariant.withOpacity(0.35),
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),
                  Text(
                    AppStrings.editTransaction,
                    style: theme.textTheme.titleLarge?.copyWith(
                      fontSize: 20,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 18),
                  SizedBox(
                    width: double.infinity,
                    child: SegmentedButton<bool>(
                      showSelectedIcon: false,
                      segments: [
                        ButtonSegment(
                          value: false,
                          label: Text(AppStrings.expense),
                          icon: const Icon(
                            Symbols.do_not_disturb_on_rounded,
                            size: 16,
                          ),
                        ),
                        ButtonSegment(
                          value: true,
                          label: Text(AppStrings.income),
                          icon: const Icon(
                            Symbols.add_circle_rounded,
                            size: 16,
                          ),
                        ),
                      ],
                      selected: {isIncome},
                      onSelectionChanged: (v) {
                        setDialogState(() {
                          isIncome = v.first;
                          final nextList = availableCategories
                              .where((c) => c.isExpense != isIncome)
                              .toList();
                          if (nextList.isNotEmpty) {
                            selectedCategory = nextList.first;
                          }
                        });
                      },
                    ),
                  ),
                  const SizedBox(height: 20),
                  Material(
                    color: appColors.secondaryContainerSolid,
                    borderRadius: BorderRadius.circular(20),
                    child: Padding(
                      padding: const EdgeInsets.all(18),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            AppStrings.amount,
                            style: theme.textTheme.labelMedium?.copyWith(
                              color: colorScheme.onSecondaryContainer
                                  .withOpacity(0.8),
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 6),
                          TextField(
                            controller: amountController,
                            keyboardType: TextInputType.number,
                            style: AppTypography.numeric(
                              fontSize: 30,
                              fontWeight: FontWeight.w800,
                              color: colorScheme.onSurface,
                            ),
                            decoration: InputDecoration(
                              border: InputBorder.none,
                              hintText: '0',
                              prefixText: '$displaySymbol ',
                              prefixStyle: AppTypography.numeric(
                                fontSize: 24,
                                fontWeight: FontWeight.w800,
                                color: colorScheme.primary,
                              ),
                              contentPadding: EdgeInsets.zero,
                            ),
                            inputFormatters: [
                              ThousandsSeparatorInputFormatter(),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 18),
                  Text(
                    AppStrings.category,
                    style: theme.textTheme.labelMedium?.copyWith(
                      fontWeight: FontWeight.w800,
                      color: colorScheme.onSurface,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: filteredCats.map((cat) {
                      final selected = selectedCategory.id == cat.id;
                      return FilterChip(
                        selected: selected,
                        showCheckmark: false,
                        label: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(cat.icon, size: 16, color: cat.color),
                            const SizedBox(width: 6),
                            Text(cat.name),
                          ],
                        ),
                        backgroundColor: Colors.transparent,
                        selectedColor: appColors.secondaryContainerSolid,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                        side: selected
                            ? BorderSide.none
                            : BorderSide(color: colorScheme.outlineVariant),
                        onSelected: (s) {
                          if (s) setDialogState(() => selectedCategory = cat);
                        },
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 18),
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
                        color: colorScheme.secondaryContainer,
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Row(
                        children: [
                          Icon(
                            Symbols.calendar_today_rounded,
                            color: colorScheme.primary,
                            size: 20,
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Text(
                              AppStrings.formatFullDate(context, selectedDate),
                              style: AppTypography.numeric(
                                fontSize: 15,
                                fontWeight: FontWeight.w600,
                                color: colorScheme.onSurface,
                              ),
                            ),
                          ),
                          Icon(
                            _chevronIcon(context),
                            color: colorScheme.onSurfaceVariant,
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: noteController,
                    decoration: InputDecoration(
                      hintText: AppStrings.noteOptional,
                      filled: true,
                      fillColor: colorScheme.secondaryContainer,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                        borderSide: BorderSide.none,
                      ),
                      prefixIcon: Icon(
                        Symbols.sticky_note_2_rounded,
                        size: 20,
                        color: colorScheme.primary,
                      ),
                    ),
                    maxLines: 2,
                  ),
                  const SizedBox(height: 22),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton(
                          onPressed: () => Navigator.pop(sheetCtx),
                          style: OutlinedButton.styleFrom(
                            padding: const EdgeInsets.symmetric(vertical: 14),
                            side: BorderSide(color: colorScheme.outline),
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
                            if (amount == null || amount <= 0) return;

                            widget.onUpdateTransaction(
                              Transaction(
                                id: transaction.id,
                                amount: amount,
                                isIncome: isIncome,
                                date: selectedDate,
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
                            padding: const EdgeInsets.symmetric(vertical: 14),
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
          );
        },
      ),
    );
  }
}

class _DayBarData {
  final String label;
  final double income;
  final double expense;

  const _DayBarData({
    required this.label,
    required this.income,
    required this.expense,
  });
}

class _DayTransactionsGroup {
  final DateTime day;
  final List<Transaction> transactions;

  const _DayTransactionsGroup({
    required this.day,
    required this.transactions,
  });
}
