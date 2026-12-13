import 'package:flutter/material.dart';
import 'package:intl/intl.dart' hide TextDirection;
import 'package:material_symbols_icons/symbols.dart';
import 'package:wallet/constants/app_strings.dart';
import 'package:wallet/model.dart';
import 'package:wallet/theme/app_theme.dart';
import 'package:wallet/utils/input_formatters.dart';

class OverviewTab extends StatelessWidget {
  final String currency;
  final String currencySymbol;
  final DateTime finalDate;
  final List<Transaction> transactions;
  final List<Category> categories;
  final VoidCallback onNavigateToTransactions;
  final Function(String) onDeleteTransaction;
  final Function(Transaction) onUpdateTransaction;
  final Function(DateTime)? onUpdateFinalDate;
  final DateTime? debugCurrentDate;
  final Function(DateTime)? onDebugDateChange;

  const OverviewTab({
    super.key,
    required this.currency,
    required this.currencySymbol,
    required this.finalDate,
    required this.transactions,
    required this.categories,
    required this.onNavigateToTransactions,
    required this.onDeleteTransaction,
    required this.onUpdateTransaction,
    this.onUpdateFinalDate,
    this.debugCurrentDate,
    this.onDebugDateChange,
  });

  DateTime get _now => debugCurrentDate ?? DateTime.now();

  Category _getCategoryById(String categoryId) {
    return categories.firstWhere(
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
    final cat =
        categories.where((c) => c.id == transaction.categoryId).firstOrNull;
    return cat != null && cat.name.trim().toLowerCase() == 'transfer';
  }

  List<Transaction> get _visibleTransactions =>
      transactions.where((t) => !_isTransferTransaction(t)).toList();

  List<Transaction> get _currentMonthTransactions {
    final now = _now;
    return _visibleTransactions
        .where((t) => t.date.year == now.year && t.date.month == now.month)
        .toList();
  }

  double get _monthIncome => _currentMonthTransactions
      .where((t) => t.isIncome)
      .fold(0.0, (sum, t) => sum + t.amount);

  double get _monthSpent => _currentMonthTransactions
      .where((t) => !t.isIncome)
      .fold(0.0, (sum, t) => sum + t.amount);

  double get _totalAvailableFunds => _monthIncome;

  double get _currentBalance => _monthIncome - _monthSpent;

  double get _todaySpent {
    final today = _now;
    return _currentMonthTransactions
        .where((t) => !t.isIncome && t.date.day == today.day)
        .fold(0.0, (sum, t) => sum + t.amount);
  }

  double get _spentBeforeToday => _monthSpent - _todaySpent;

  double get _availableBeforeTodaySpending => _monthIncome - _spentBeforeToday;

  bool get _isPastFinalDate {
    final now = _now;
    final today = DateTime(now.year, now.month, now.day);
    final finalDay = DateTime(finalDate.year, finalDate.month, finalDate.day);
    return today.isAfter(finalDay);
  }

  int get _daysLeft {
    if (_isPastFinalDate) return 0;
    final now = _now;
    final today = DateTime(now.year, now.month, now.day);
    final finalDay = DateTime(finalDate.year, finalDate.month, finalDate.day);
    return (finalDay.difference(today).inDays + 1).clamp(1, 999999);
  }

  double get _baseDailyAllowance {
    if (_isPastFinalDate ||
        _daysLeft <= 0 ||
        _availableBeforeTodaySpending <= 0) {
      return 0;
    }
    return _availableBeforeTodaySpending / _daysLeft;
  }

  double get _totalSurplusBeforeToday {
    if (_currentMonthTransactions.isEmpty ||
        _availableBeforeTodaySpending <= 0) {
      return 0;
    }
    final now = _now;
    final today = DateTime(now.year, now.month, now.day);
    final finalDay = DateTime(finalDate.year, finalDate.month, finalDate.day);

    final expensesBeforeToday = _currentMonthTransactions.where((t) {
      final tDate = DateTime(t.date.year, t.date.month, t.date.day);
      return !t.isIncome && tDate.isBefore(today);
    });
    if (expensesBeforeToday.isEmpty) return 0;

    final earliest = expensesBeforeToday
        .reduce((a, b) => a.date.isBefore(b.date) ? a : b)
        .date;
    DateTime checkDate = DateTime(earliest.year, earliest.month, earliest.day);
    double totalSurplus = 0;

    while (checkDate.isBefore(today)) {
      final daySpent = _currentMonthTransactions
          .where((t) {
            final d = DateTime(t.date.year, t.date.month, t.date.day);
            return !t.isIncome && d.isAtSameMomentAs(checkDate);
          })
          .fold(0.0, (s, t) => s + t.amount);

      final spentBeforeDay = _currentMonthTransactions
          .where((t) {
            final d = DateTime(t.date.year, t.date.month, t.date.day);
            return !t.isIncome && d.isBefore(checkDate);
          })
          .fold(0.0, (s, t) => s + t.amount);

      final balStart = _monthIncome - spentBeforeDay;
      final daysLeftThen =
          (finalDay.difference(checkDate).inDays + 1).clamp(1, 999999);
      final dayAllowance =
          (balStart > 0 && daysLeftThen > 0) ? balStart / daysLeftThen : 0.0;

      totalSurplus += dayAllowance - daySpent;
      if (totalSurplus < 0) totalSurplus = 0;
      checkDate = checkDate.add(const Duration(days: 1));
    }
    return totalSurplus;
  }

  double get _rolloverAmount {
    if (_isPastFinalDate || _baseDailyAllowance <= 0) return 0;
    final total = _totalSurplusBeforeToday;
    if (total <= 0) return 0;
    final maxPossible = (_availableBeforeTodaySpending - _baseDailyAllowance)
        .clamp(0.0, _baseDailyAllowance);
    return total.clamp(0.0, maxPossible).toDouble();
  }

  double get _todayBudgetRemaining {
    final base = _baseDailyAllowance.roundToDouble();
    final rollover = _rolloverAmount.roundToDouble();
    return base + rollover - _todaySpent;
  }

  String _formatCurrency(
    BuildContext context,
    double amount, {
    String? forceSign,
  }) {
    return AppStrings.formatCurrency(
      context,
      amount,
      currency,
      currencySymbol,
      forceSign: forceSign,
    );
  }

  IconData _chevronIcon(BuildContext context) {
    return Directionality.of(context) == TextDirection.rtl
        ? Symbols.chevron_left_rounded
        : Symbols.chevron_right_rounded;
  }

  void _showDatePickerDialog(BuildContext context, ThemeData theme) async {
    final picked = await showDatePicker(
      context: context,
      initialDate: finalDate.isBefore(_now) ? _now : finalDate,
      firstDate: _now,
      lastDate: _now.add(const Duration(days: 3650)),
      builder: (context, child) => Theme(data: theme, child: child!),
    );
    if (picked != null && picked != finalDate && onUpdateFinalDate != null) {
      onUpdateFinalDate!(picked);
    }
  }

  void _showBudgetExplanationBottomSheet(
    BuildContext context,
    ThemeData theme,
  ) {
    final colorScheme = theme.colorScheme;
    final appColors = AppColors.of(context);
    final baseRounded = _baseDailyAllowance.roundToDouble();
    final rolloverRounded = _rolloverAmount.roundToDouble();

    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (sheetCtx) => Container(
        decoration: BoxDecoration(
          color: colorScheme.surface,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
        ),
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(22, 14, 22, 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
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
                  AppStrings.budgetBreakdown,
                  style: theme.textTheme.titleLarge?.copyWith(
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                    color: colorScheme.onSurface,
                  ),
                ),
                const SizedBox(height: 18),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 18,
                    vertical: 16,
                  ),
                  decoration: BoxDecoration(
                    color: colorScheme.secondaryContainer,
                    borderRadius: BorderRadius.circular(18),
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (!_isPastFinalDate) ...[
                        _buildBreakdownRow(
                          theme,
                          label: AppStrings.baseDailyAllowance,
                          value: _formatCurrency(context, baseRounded),
                          valueColor: colorScheme.onSurface,
                        ),
                        const SizedBox(height: 14),
                        _buildBreakdownRow(
                          theme,
                          label: AppStrings.rolloverFromPreviousDays,
                          value: _formatCurrency(
                            context,
                            rolloverRounded,
                            forceSign: rolloverRounded > 0 ? '+' : null,
                          ),
                          valueColor: rolloverRounded > 0
                              ? appColors.income
                              : colorScheme.onSurfaceVariant,
                        ),
                        const SizedBox(height: 14),
                        _buildBreakdownRow(
                          theme,
                          label: AppStrings.todaysSpending,
                          value: _formatCurrency(
                            context,
                            _todaySpent,
                            forceSign: _todaySpent > 0 ? '-' : null,
                          ),
                          valueColor: _todaySpent > 0
                              ? appColors.expense
                              : colorScheme.onSurfaceVariant,
                        ),
                      ] else ...[
                        _buildBreakdownRow(
                          theme,
                          label: AppStrings.finalBalance,
                          value: _formatCurrency(context, _currentBalance),
                          valueColor: _currentBalance >= 0
                              ? appColors.income
                              : appColors.expense,
                        ),
                        const SizedBox(height: 14),
                        _buildBreakdownRow(
                          theme,
                          label: AppStrings.startingBudget,
                          value: _formatCurrency(context, _totalAvailableFunds),
                          valueColor: colorScheme.onSurface,
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: 18),
                SizedBox(
                  height: 50,
                  child: FilledButton(
                    onPressed: () => Navigator.pop(sheetCtx),
                    style: FilledButton.styleFrom(
                      backgroundColor: colorScheme.primary,
                      foregroundColor: colorScheme.onPrimary,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    child: Text(
                      AppStrings.close,
                      style: const TextStyle(
                        fontFamily: AppTypography.textFamily,
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildBreakdownRow(
    ThemeData theme, {
    required String label,
    required String value,
    required Color valueColor,
  }) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Expanded(
          child: Text(
            label,
            style: TextStyle(
              fontFamily: AppTypography.textFamily,
              fontSize: 14,
              fontWeight: FontWeight.w600,
              color: theme.colorScheme.onSurface,
            ),
          ),
        ),
        const SizedBox(width: 12),
        Text(
          value,
          style: AppTypography.numeric(
            fontSize: 14.5,
            fontWeight: FontWeight.w700,
            color: valueColor,
          ),
        ),
      ],
    );
  }

  void _showTransactionOptionsDialog(
    BuildContext context,
    Transaction transaction,
  ) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    showModalBottomSheet(
      context: context,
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
                    _showEditTransactionDialog(context, transaction);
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
                    _showDeleteConfirmationDialog(context, transaction);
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
    BuildContext context,
    Transaction transaction,
  ) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final appColors = AppColors.of(context);
    final category = _getCategoryById(transaction.categoryId);

    showDialog(
      context: context,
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
                          AppStrings.formatFullDate(context, transaction.date),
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
                    _formatCurrency(context, transaction.amount),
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
              onDeleteTransaction(transaction.id);
              Navigator.pop(dialogCtx);
              ScaffoldMessenger.of(context).showSnackBar(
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
    BuildContext context,
    Transaction transaction,
  ) {
    final availableCategories = categories
        .where((c) => c.name.trim().toLowerCase() != 'transfer')
        .toList();
    if (availableCategories.isEmpty) return;

    final amountController = TextEditingController(
      text: NumberFormat('#,##0', 'en_US').format(transaction.amount),
    );
    final noteController = TextEditingController(text: transaction.note);
    final displaySymbol = AppStrings.localizedCurrencySymbol(
      context,
      currency,
      currencySymbol,
    );
    final messenger = ScaffoldMessenger.of(context);

    bool isIncome = transaction.isIncome;
    Category selectedCategory = _getCategoryById(transaction.categoryId);
    DateTime selectedDate = transaction.date;
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final appColors = AppColors.of(context);

    showModalBottomSheet(
      context: context,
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
                          if (s) {
                            setDialogState(() => selectedCategory = cat);
                          }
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

                            onUpdateTransaction(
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

  @override
  Widget build(BuildContext context) {
    AppStrings.init(context);
    final theme = Theme.of(context);
    final sortedTransactions = _visibleTransactions.toList()
      ..sort((a, b) => b.date.compareTo(a.date));
    final latestTransactions = sortedTransactions.take(5).toList();

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
      children: [
        _buildBalanceHeader(theme, context),
        const SizedBox(height: 10),
        _buildMonthQuickStats(theme, context),
        const SizedBox(height: 10),
        _buildDailySpendingCard(theme, context),
        const SizedBox(height: 22),
        _buildSectionHeader(
          theme,
          AppStrings.transactions,
          AppStrings.viewAll,
          onNavigateToTransactions,
        ),
        const SizedBox(height: 8),
        _buildTransactionsList(theme, context, latestTransactions),
        const SizedBox(height: 176),
      ],
    );
  }

  Widget _buildBalanceHeader(ThemeData theme, BuildContext context) {
    final colorScheme = theme.colorScheme;
    final progress = _totalAvailableFunds > 0
        ? (_currentBalance / _totalAvailableFunds).clamp(0.0, 1.0)
        : 0.0;

    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 4, 4, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      AppStrings.currentBalance,
                      style: theme.textTheme.labelMedium?.copyWith(
                        color: colorScheme.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      _formatCurrency(context, _currentBalance),
                      style: AppTypography.heroBalance(colorScheme.onSurface),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      AppStrings.format(AppStrings.ofBudget, [
                        _formatCurrency(context, _totalAvailableFunds),
                      ]),
                      style: AppTypography.numeric(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              InkWell(
                onTap: onUpdateFinalDate != null
                    ? () => _showDatePickerDialog(context, theme)
                    : null,
                borderRadius: BorderRadius.circular(20),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    color: _isPastFinalDate
                        ? colorScheme.errorContainer
                        : colorScheme.secondaryContainer,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        _isPastFinalDate
                            ? Symbols.event_busy_rounded
                            : Symbols.calendar_today_rounded,
                        size: 14,
                        color: _isPastFinalDate
                            ? colorScheme.onErrorContainer
                            : colorScheme.onSecondaryContainer,
                      ),
                      const SizedBox(width: 6),
                      Text(
                        _isPastFinalDate
                            ? '${AppStrings.ended} • ${AppStrings.formatShortDate(context, finalDate)}'
                            : AppStrings.formatDaysCount(context, _daysLeft),
                        style: AppTypography.numeric(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: _isPastFinalDate
                              ? colorScheme.onErrorContainer
                              : colorScheme.onSecondaryContainer,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: LinearProgressIndicator(
              value: progress,
              minHeight: 6,
              color: colorScheme.primary,
              backgroundColor: colorScheme.surfaceContainerHighest,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMonthQuickStats(ThemeData theme, BuildContext context) {
    final colorScheme = theme.colorScheme;
    final appColors = AppColors.of(context);

    Widget tile(String label, double val, IconData icon, Color color) {
      return Expanded(
        child: Material(
          color: colorScheme.secondaryContainer,
          borderRadius: BorderRadius.circular(20),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
            child: Row(
              children: [
                Container(
                  width: 38,
                  height: 38,
                  decoration: BoxDecoration(
                    color: color.withAlpha(0x24),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(icon, color: color, size: 19),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        label,
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: colorScheme.onSurfaceVariant,
                        ),
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 2),
                      Text(
                        _formatCurrency(context, val),
                        style: AppTypography.numeric(
                          fontSize: 14,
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

    return Row(
      children: [
        tile(
          AppStrings.thisMonthSpent,
          _monthSpent,
          Symbols.trending_down_rounded,
          appColors.expense,
        ),
        const SizedBox(width: 8),
        tile(
          AppStrings.thisMonthIncome,
          _monthIncome,
          Symbols.trending_up_rounded,
          appColors.income,
        ),
      ],
    );
  }

  Widget _buildDailySpendingCard(ThemeData theme, BuildContext context) {
    final colorScheme = theme.colorScheme;
    final appColors = AppColors.of(context);

    if (_isPastFinalDate) {
      return GestureDetector(
        onTap: () => _showBudgetExplanationBottomSheet(context, theme),
        child: Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(24),
            color: _currentBalance >= 0
                ? appColors.dailyCardBackground
                : appColors.dailyCardOverBackground,
          ),
          padding: const EdgeInsets.all(24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    AppStrings.budgetPeriodEnded,
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w600,
                      color: colorScheme.onSurfaceVariant,
                    ),
                  ),
                  Icon(
                    Symbols.info_rounded,
                    size: 20,
                    color: colorScheme.onSurfaceVariant,
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Text(
                _formatCurrency(context, _currentBalance),
                style: AppTypography.numeric(
                  fontSize: 32,
                  fontWeight: FontWeight.w800,
                  color: colorScheme.onSurface,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                _currentBalance >= 0
                    ? AppStrings.stayedWithinBudget
                    : AppStrings.overspent,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
      );
    }

    if (_totalAvailableFunds <= 0) {
      return Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(24),
          color: appColors.dailyCardBackground,
        ),
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  AppStrings.todaysSpending,
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w600,
                    color: colorScheme.onSurfaceVariant,
                  ),
                ),
                Icon(
                  Symbols.info_rounded,
                  size: 20,
                  color: colorScheme.onSurfaceVariant,
                ),
              ],
            ),
            const SizedBox(height: 10),
            Text(
              _formatCurrency(context, _todaySpent),
              style: AppTypography.numeric(
                fontSize: 32,
                fontWeight: FontWeight.w800,
                color: colorScheme.onSurface,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              AppStrings.setBudgetHint,
              style: theme.textTheme.bodySmall?.copyWith(
                color: colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
      );
    }

    final remainingBudget = _todayBudgetRemaining;
    final isOverBudget = remainingBudget < 0;

    return GestureDetector(
      onTap: () => _showBudgetExplanationBottomSheet(context, theme),
      child: Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(24),
          color: isOverBudget
              ? appColors.dailyCardOverBackground
              : appColors.dailyCardBackground,
        ),
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  AppStrings.todaysBudgetRemaining,
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w600,
                    color: colorScheme.onSurfaceVariant,
                  ),
                ),
                Icon(
                  Symbols.info_rounded,
                  size: 20,
                  color: colorScheme.onSurfaceVariant,
                ),
              ],
            ),
            const SizedBox(height: 10),
            Text(
              _formatCurrency(context, remainingBudget),
              style: AppTypography.numeric(
                fontSize: 32,
                fontWeight: FontWeight.w800,
                color: colorScheme.onSurface,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              '${AppStrings.todaysSpending}: ${_formatCurrency(context, _todaySpent)}',
              style: AppTypography.numeric(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSectionHeader(
    ThemeData theme,
    String title,
    String actionLabel,
    VoidCallback onAction,
  ) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            title,
            style: AppTypography.sectionTitle(theme.colorScheme.onSurface),
          ),
          TextButton(
            onPressed: onAction,
            style: TextButton.styleFrom(
              visualDensity: VisualDensity.compact,
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            ),
            child: Text(
              actionLabel,
              style: theme.textTheme.labelMedium?.copyWith(
                color: theme.colorScheme.primary,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTransactionsList(
    ThemeData theme,
    BuildContext context,
    List<Transaction> latestTransactions,
  ) {
    final colorScheme = theme.colorScheme;
    final appColors = AppColors.of(context);

    if (latestTransactions.isEmpty) {
      return _buildEmptyState(
        theme,
        Symbols.receipt_long_rounded,
        AppStrings.noTransactionsInPeriod,
      );
    }

    return Column(
      children: latestTransactions.map((transaction) {
        final category = _getCategoryById(transaction.categoryId);
        final dateText = AppStrings.formatShortDate(context, transaction.date);
        final noteText = transaction.note.trim();
        final subtitleText =
            noteText.isNotEmpty ? '$dateText • $noteText' : dateText;

        return Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Material(
            color: colorScheme.secondaryContainer,
            borderRadius: BorderRadius.circular(20),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: () => _showTransactionOptionsDialog(context, transaction),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 14,
                ),
                child: Row(
                  children: [
                    Container(
                      width: 48,
                      height: 48,
                      decoration: BoxDecoration(
                        color: category.color.withAlpha(0x24),
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Icon(
                        category.icon,
                        color: category.color,
                        size: 22,
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            category.name,
                            style: AppTypography.cardTitle(
                              colorScheme.onSurface,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          const SizedBox(height: 2),
                          Text(
                            subtitleText,
                            style: AppTypography.numeric(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w500,
                              color: colorScheme.onSurfaceVariant,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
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
            ),
          ),
        );
      }).toList(),
    );
  }

  Widget _buildEmptyState(ThemeData theme, IconData icon, String label) {
    final colorScheme = theme.colorScheme;
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 32),
        child: Column(
          children: [
            Container(
              width: 64,
              height: 64,
              decoration: BoxDecoration(
                color: colorScheme.secondaryContainer,
                borderRadius: BorderRadius.circular(20),
              ),
              child: Icon(
                icon,
                size: 30,
                color: colorScheme.onSecondaryContainer,
              ),
            ),
            const SizedBox(height: 14),
            Text(
              label,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
