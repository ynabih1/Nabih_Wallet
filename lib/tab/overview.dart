import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:wallet/constants/app_strings.dart';
import 'package:wallet/model.dart';
import 'package:wallet/utils/input_formatters.dart';

class OverviewTab extends StatelessWidget {
  final String currency;
  final String currencySymbol;
  final double totalBudget;
  final DateTime finalDate;
  final List<Transaction> transactions;
  final List<Account> accounts;
  final List<Category> categories;
  final VoidCallback onNavigateToAccounts;
  final VoidCallback onNavigateToTransactions;
  final Function(String) onDeleteTransaction;
  final Function(Transaction) onUpdateTransaction;
  final Function(DateTime)? onUpdateFinalDate;
  final DateTime? debugCurrentDate;
  final Function(DateTime)? onDebugDateChange;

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

  const OverviewTab({
    super.key,
    required this.currency,
    required this.currencySymbol,
    required this.totalBudget,
    required this.finalDate,
    required this.transactions,
    required this.accounts,
    required this.categories,
    required this.onNavigateToAccounts,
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
        icon: Icons.help_outline,
        color: Colors.grey,
        isExpense: true,
      ),
    );
  }

  Account _getAccountById(String accountId) {
    return accounts.firstWhere(
      (a) => a.id == accountId,
      orElse: () => accounts.isNotEmpty
          ? accounts.first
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

  String _accountTypeLabel(BuildContext context, AccountType type) {
    final isAr = Localizations.maybeLocaleOf(context)?.languageCode == 'ar';
    switch (type) {
      case AccountType.wallet:
        return isAr ? 'المحفظة' : 'Wallet';
      case AccountType.bank:
        return isAr ? 'البنك' : 'Bank';
      case AccountType.card:
        return isAr ? 'بطاقة' : 'Card';
      case AccountType.savings:
        return isAr ? 'ادخار' : 'Savings';
      case AccountType.investment:
        return isAr ? 'استثمار' : 'Investment';
    }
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

  bool _isTransferTransaction(Transaction transaction) =>
      _getCategoryById(transaction.categoryId).name.toLowerCase() == 'transfer';

  bool _isSavingsAccount(Transaction transaction) {
    try {
      return accounts.firstWhere((a) => a.id == transaction.accountId).type ==
          AccountType.savings;
    } catch (_) {
      return false;
    }
  }

  bool _isIncomingFromSavings(Transaction t) {
    if (!_isTransferTransaction(t) || !t.isIncome || _isSavingsAccount(t)) {
      return false;
    }
    final baseId = t.id.replaceAll('_in', '');
    return transactions.any(
      (other) => other.id == '${baseId}_out' && _isSavingsAccount(other),
    );
  }

  bool _shouldCountForBudget(Transaction t) {
    if (_isSavingsAccount(t)) return false;
    if (!_isTransferTransaction(t)) return true;
    if (_isIncomingFromSavings(t)) return true;

    final baseId = t.id.replaceAll('_out', '').replaceAll('_in', '');
    final pairedIn = transactions.firstWhere(
      (other) => other.id == '${baseId}_in',
      orElse: () => t,
    );
    return _isSavingsAccount(pairedIn);
  }

  double get _effectiveInitialBudget {
    if (accounts.isEmpty) return totalBudget;
    return accounts
        .where((a) => a.type != AccountType.savings)
        .fold(0.0, (sum, a) => sum + a.initialBalance);
  }

  double get _allTimeIncome => transactions
      .where((t) => t.isIncome && _shouldCountForBudget(t))
      .fold(0.0, (sum, t) => sum + t.amount);

  double get _allTimeSpent => transactions
      .where((t) => !t.isIncome && _shouldCountForBudget(t))
      .fold(0.0, (sum, t) => sum + t.amount);

  double get _totalAvailableFunds => _effectiveInitialBudget + _allTimeIncome;

  double get _currentBalance => _totalAvailableFunds - _allTimeSpent;

  double get _monthIncome {
    final now = _now;
    return transactions
        .where(
          (t) =>
              t.isIncome &&
              _shouldCountForBudget(t) &&
              t.date.year == now.year &&
              t.date.month == now.month,
        )
        .fold(0.0, (sum, t) => sum + t.amount);
  }

  double get _monthSpent {
    final now = _now;
    return transactions
        .where(
          (t) =>
              !t.isIncome &&
              _shouldCountForBudget(t) &&
              t.date.year == now.year &&
              t.date.month == now.month,
        )
        .fold(0.0, (sum, t) => sum + t.amount);
  }

  double get _balanceAtStartOfDay {
    final now = _now;
    final today = DateTime(now.year, now.month, now.day);
    double balance = _effectiveInitialBudget;
    for (final t in transactions) {
      final tDate = DateTime(t.date.year, t.date.month, t.date.day);
      if (!tDate.isBefore(today) || !_shouldCountForBudget(t)) continue;
      balance += t.isIncome ? t.amount : -t.amount;
    }
    return balance;
  }

  double get _todaySpent {
    final today = _now;
    return transactions
        .where(
          (t) =>
              !t.isIncome &&
              _shouldCountForBudget(t) &&
              t.date.year == today.year &&
              t.date.month == today.month &&
              t.date.day == today.day,
        )
        .fold(0.0, (sum, t) => sum + t.amount);
  }

  double get _todayIncome {
    final today = _now;
    return transactions
        .where(
          (t) =>
              t.isIncome &&
              _shouldCountForBudget(t) &&
              t.date.year == today.year &&
              t.date.month == today.month &&
              t.date.day == today.day,
        )
        .fold(0.0, (sum, t) => sum + t.amount);
  }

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
    if (_isPastFinalDate || _daysLeft <= 0 || _balanceAtStartOfDay <= 0) {
      return 0;
    }
    return _balanceAtStartOfDay / _daysLeft;
  }

  double get _totalSurplusBeforeToday {
    if (transactions.isEmpty || _balanceAtStartOfDay <= 0) return 0;
    final now = _now;
    final today = DateTime(now.year, now.month, now.day);
    final monthStart = DateTime(now.year, now.month, 1);

    final beforeTodayInMonth = transactions.where((t) {
      final tDate = DateTime(t.date.year, t.date.month, t.date.day);
      return !tDate.isBefore(monthStart) && tDate.isBefore(today);
    });
    if (beforeTodayInMonth.isEmpty) return 0;

    final earliest = beforeTodayInMonth
        .reduce((a, b) => a.date.isBefore(b.date) ? a : b)
        .date;
    DateTime checkDate = DateTime(earliest.year, earliest.month, earliest.day);
    double totalSurplus = 0;

    while (checkDate.isBefore(today)) {
      final dayTxs = transactions.where((t) {
        final d = DateTime(t.date.year, t.date.month, t.date.day);
        return d.isAtSameMomentAs(checkDate);
      });

      final daySpent = dayTxs
          .where((t) => !t.isIncome && _shouldCountForBudget(t))
          .fold(0.0, (s, t) => s + t.amount);
      final dayIncome = dayTxs
          .where((t) => t.isIncome && _shouldCountForBudget(t))
          .fold(0.0, (s, t) => s + t.amount);

      final finalDay = DateTime(finalDate.year, finalDate.month, finalDate.day);
      final daysLeftThen = (finalDay.difference(checkDate).inDays + 1).clamp(
        1,
        999999,
      );

      double balStart = _effectiveInitialBudget;
      for (final t in transactions) {
        final d = DateTime(t.date.year, t.date.month, t.date.day);
        if (d.isBefore(checkDate) && _shouldCountForBudget(t)) {
          balStart += t.isIncome ? t.amount : -t.amount;
        }
      }

      final dayAllowance = (balStart > 0 && daysLeftThen > 0)
          ? balStart / daysLeftThen
          : 0.0;
      totalSurplus += dayAllowance + dayIncome - daySpent;
      if (totalSurplus < 0) totalSurplus = 0;
      checkDate = checkDate.add(const Duration(days: 1));
    }
    return totalSurplus;
  }

  double get _rolloverAmount {
    if (_isPastFinalDate || _baseDailyAllowance <= 0) return 0;
    final total = _totalSurplusBeforeToday;
    return total <= 0 ? 0 : total.clamp(0, _baseDailyAllowance).toDouble();
  }

  double get _distributedExcess {
    if (_daysLeft <= 1 || _isPastFinalDate || _baseDailyAllowance <= 0) {
      return 0;
    }
    final excess = _totalSurplusBeforeToday - _baseDailyAllowance;
    return excess > 0 ? excess / (_daysLeft - 1) : 0;
  }

  double get _dailyAllowanceWithRollover =>
      _baseDailyAllowance + _rolloverAmount + _distributedExcess;

  double _getAccountBalance(String accountId) {
    final account = _getAccountById(accountId);
    double balance = account.initialBalance;
    for (final t in transactions.where((t) => t.accountId == accountId)) {
      balance += t.isIncome ? t.amount : -t.amount;
    }
    return balance;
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
    final remainingBudget =
        _dailyAllowanceWithRollover + _todayIncome - _todaySpent;
    final isOverBudget = remainingBudget < 0;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheetCtx) => Container(
        decoration: BoxDecoration(
          color: theme.colorScheme.surface,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
        ),
        child: DraggableScrollableSheet(
          initialChildSize: 0.6,
          minChildSize: 0.4,
          maxChildSize: 0.95,
          expand: false,
          builder: (context, scrollController) => Column(
            children: [
              Center(
                child: Container(
                  width: 32,
                  height: 4,
                  margin: const EdgeInsets.symmetric(vertical: 12),
                  decoration: BoxDecoration(
                    color: theme.colorScheme.onSurfaceVariant.withOpacity(0.4),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 24),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      AppStrings.budgetBreakdown,
                      style: theme.textTheme.titleLarge?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.close),
                      onPressed: () => Navigator.pop(sheetCtx),
                    ),
                  ],
                ),
              ),
              const Divider(height: 1),
              Expanded(
                child: SingleChildScrollView(
                  controller: scrollController,
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (!_isPastFinalDate) ...[
                        _buildExplanationRow(
                          context,
                          theme,
                          AppStrings.baseDailyAllowance,
                          _baseDailyAllowance,
                          Icons.calendar_today,
                          theme.colorScheme.primary,
                        ),
                        const SizedBox(height: 12),
                        _buildExplanationRow(
                          context,
                          theme,
                          AppStrings.rolloverFromPreviousDays,
                          _rolloverAmount,
                          Icons.trending_up,
                          Colors.green,
                        ),
                        const SizedBox(height: 12),
                        _buildExplanationRow(
                          context,
                          theme,
                          AppStrings.todaysIncome,
                          _todayIncome,
                          Icons.add_circle,
                          Colors.teal,
                        ),
                        const SizedBox(height: 12),
                        _buildExplanationRow(
                          context,
                          theme,
                          AppStrings.todaysSpending,
                          -_todaySpent,
                          Icons.remove_circle,
                          Colors.red,
                        ),
                        const Divider(height: 24),
                        _buildExplanationRow(
                          context,
                          theme,
                          AppStrings.remainingBudget,
                          remainingBudget,
                          Icons.account_balance_wallet,
                          isOverBudget ? Colors.red : Colors.green,
                          isBold: true,
                        ),
                      ] else ...[
                        _buildExplanationRow(
                          context,
                          theme,
                          AppStrings.finalBalance,
                          _currentBalance,
                          Icons.account_balance_wallet,
                          _currentBalance >= 0 ? Colors.green : Colors.red,
                          isBold: true,
                        ),
                        const SizedBox(height: 12),
                        _buildExplanationRow(
                          context,
                          theme,
                          AppStrings.startingBudget,
                          _totalAvailableFunds,
                          Icons.monetization_on,
                          theme.colorScheme.primary,
                        ),
                      ],
                      const SizedBox(height: 16),
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: theme.colorScheme.surfaceContainerHighest,
                          borderRadius: BorderRadius.circular(16),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Icon(
                                  Icons.lightbulb_outline,
                                  size: 16,
                                  color: theme.colorScheme.primary,
                                ),
                                const SizedBox(width: 8),
                                Text(
                                  _isPastFinalDate
                                      ? AppStrings.periodSummary
                                      : AppStrings.howItWorks,
                                  style: theme.textTheme.labelLarge?.copyWith(
                                    fontWeight: FontWeight.bold,
                                    color: theme.colorScheme.primary,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 8),
                            Text(
                              _isPastFinalDate
                                  ? (_currentBalance >= 0
                                        ? AppStrings.periodEndedSuccess
                                        : AppStrings.periodEndedOverspent)
                                  : AppStrings.budgetExplanationText,
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: theme.colorScheme.onSurfaceVariant,
                                height: 1.5,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildExplanationRow(
    BuildContext context,
    ThemeData theme,
    String label,
    double amount,
    IconData icon,
    Color color, {
    bool isBold = false,
  }) {
    return Row(
      children: [
        Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: color.withOpacity(0.1),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Icon(icon, size: 20, color: color),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Text(
            label,
            style: theme.textTheme.bodyMedium?.copyWith(
              fontWeight: isBold ? FontWeight.bold : FontWeight.normal,
            ),
          ),
        ),
        Text(
          _formatCurrency(context, amount),
          style: theme.textTheme.bodyLarge?.copyWith(
            fontWeight: isBold ? FontWeight.bold : FontWeight.w600,
            color: amount < 0 ? Colors.red : color,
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
              onDeleteTransaction(transaction.id);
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
      currency,
      currencySymbol,
    );

    final isTransfer = _isTransferTransaction(transaction);
    String transactionType = isTransfer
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
                if (!isTransfer) ...[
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
                          selectedCategory = categories.firstWhere(
                            (c) =>
                                c.isExpense != (transactionType == 'income') &&
                                c.name != 'Transfer',
                            orElse: () => categories.first,
                          );
                        });
                      },
                    ),
                  ),
                ],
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
                  children: accounts.map((acc) {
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
                if (!isTransfer) ...[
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
                    children: categories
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
                        onPressed: () => Navigator.pop(context),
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
                          final transferCat = categories.firstWhere(
                            (c) => c.name == 'Transfer',
                            orElse: () => selectedCategory,
                          );
                          onUpdateTransaction(
                            Transaction(
                              id: transaction.id,
                              amount: amount,
                              isIncome: isTransfer
                                  ? transaction.isIncome
                                  : transactionType == 'income',
                              date: selectedDate,
                              accountId: selectedAccount.id,
                              categoryId: isTransfer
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

  @override
  Widget build(BuildContext context) {
    AppStrings.init(context);
    final theme = Theme.of(context);
    final sortedTransactions = transactions.toList()
      ..sort((a, b) => b.date.compareTo(a.date));
    final latestTransactions = sortedTransactions.take(5).toList();

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
      children: [
        _buildBalanceHeader(theme, context),
        const SizedBox(height: 10),
        _buildMonthQuickStats(theme, context),
        const SizedBox(height: 10),
        _buildDailySpendingCard(theme, context),
        const SizedBox(height: 20),
        _buildSectionHeader(
          theme,
          AppStrings.accounts,
          AppStrings.viewAll,
          onNavigateToAccounts,
        ),
        const SizedBox(height: 8),
        _buildAccountsList(theme, context),
        const SizedBox(height: 20),
        _buildSectionHeader(
          theme,
          AppStrings.transactions,
          AppStrings.viewAll,
          onNavigateToTransactions,
        ),
        const SizedBox(height: 8),
        _buildTransactionsList(theme, context, latestTransactions),
        const SizedBox(height: 140),
      ],
    );
  }

  Widget _buildBalanceHeader(ThemeData theme, BuildContext context) {
    final progress = _totalAvailableFunds > 0
        ? (_currentBalance / _totalAvailableFunds).clamp(0.0, 1.0)
        : 0.0;

    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 8, 4, 8),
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
                      style: theme.textTheme.labelLarge?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      _formatCurrency(context, _currentBalance),
                      style: theme.textTheme.displaySmall?.copyWith(
                        fontWeight: FontWeight.w700,
                        color: theme.colorScheme.onSurface,
                        height: 1.1,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      AppStrings.format(AppStrings.ofBudget, [
                        _formatCurrency(context, _totalAvailableFunds),
                      ]),
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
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
                        ? theme.colorScheme.errorContainer
                        : theme.colorScheme.secondaryContainer.withOpacity(0.55),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        _isPastFinalDate
                            ? Icons.event_busy_rounded
                            : Icons.calendar_today_rounded,
                        size: 14,
                        color: _isPastFinalDate
                            ? theme.colorScheme.onErrorContainer
                            : theme.colorScheme.onSecondaryContainer,
                      ),
                      const SizedBox(width: 6),
                      Text(
                        _isPastFinalDate
                            ? '${AppStrings.ended} • ${_formatShortDate(context, finalDate)}'
                            : AppStrings.formatDaysCount(context, _daysLeft),
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: _isPastFinalDate
                              ? theme.colorScheme.onErrorContainer
                              : theme.colorScheme.onSecondaryContainer,
                          fontWeight: FontWeight.w600,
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
              color: theme.colorScheme.primary,
              backgroundColor: theme.colorScheme.surfaceContainerHighest,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMonthQuickStats(ThemeData theme, BuildContext context) {
    final isAr = Localizations.maybeLocaleOf(context)?.languageCode == 'ar';
    final monthSpentLabel = isAr ? 'مصروف الشهر' : 'This Month Spent';
    final monthIncomeLabel = isAr ? 'دخل الشهر' : 'This Month Income';

    Widget tile(String label, double val, IconData icon, Color color) {
      return Expanded(
        child: Material(
          color: theme.colorScheme.secondaryContainer.withOpacity(0.55),
          borderRadius: BorderRadius.circular(18),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            child: Row(
              children: [
                Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                    color: color.withOpacity(0.12),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Icon(icon, color: color, size: 18),
                ),
                const SizedBox(width: 10),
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
                        _formatCurrency(context, val),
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

    return Row(
      children: [
        tile(
          monthSpentLabel,
          _monthSpent,
          Icons.trending_down_rounded,
          Colors.red,
        ),
        const SizedBox(width: 8),
        tile(
          monthIncomeLabel,
          _monthIncome,
          Icons.trending_up_rounded,
          Colors.green,
        ),
      ],
    );
  }

  Widget _buildDailySpendingCard(ThemeData theme, BuildContext context) {
    if (_isPastFinalDate) {
      return GestureDetector(
        onTap: () => _showBudgetExplanationBottomSheet(context, theme),
        child: Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(24),
            color: _currentBalance >= 0
                ? theme.colorScheme.secondaryContainer.withOpacity(0.55)
                : theme.colorScheme.errorContainer.withOpacity(0.35),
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
                    style: theme.textTheme.titleMedium?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                  Icon(
                    Icons.info_outline,
                    size: 20,
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Text(
                _formatCurrency(context, _currentBalance),
                style: theme.textTheme.headlineLarge?.copyWith(
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                _currentBalance >= 0
                    ? AppStrings.stayedWithinBudget
                    : AppStrings.overspent,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
      );
    }

    if (_totalAvailableFunds <= 0) {
      return InkWell(
        onTap: onNavigateToAccounts,
        borderRadius: BorderRadius.circular(24),
        child: Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(24),
            color: theme.colorScheme.secondaryContainer.withOpacity(0.55),
          ),
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    AppStrings.todaysSpending,
                    style: theme.textTheme.titleMedium?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                  Icon(
                    Icons.account_balance_wallet_outlined,
                    size: 20,
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Text(
                _formatCurrency(context, _todaySpent),
                style: theme.textTheme.headlineLarge?.copyWith(
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                AppStrings.setBudgetHint,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
          ),
        ),
      );
    }

    final remainingBudget =
        _dailyAllowanceWithRollover + _todayIncome - _todaySpent;
    final isOverBudget = remainingBudget < 0;

    return GestureDetector(
      onTap: () => _showBudgetExplanationBottomSheet(context, theme),
      child: Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(24),
          color: isOverBudget
              ? theme.colorScheme.errorContainer.withOpacity(0.35)
              : theme.colorScheme.secondaryContainer.withOpacity(0.55),
        ),
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  AppStrings.todaysBudgetRemaining,
                  style: theme.textTheme.titleMedium?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
                Icon(
                  Icons.info_outline,
                  size: 20,
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ],
            ),
            const SizedBox(height: 10),
            Text(
              _formatCurrency(context, remainingBudget),
              style: theme.textTheme.headlineLarge?.copyWith(
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              '${AppStrings.todaysSpending}: ${_formatCurrency(context, _todaySpent)}',
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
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
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          title,
          style: theme.textTheme.titleMedium?.copyWith(
            fontWeight: FontWeight.w700,
          ),
        ),
        TextButton(
          onPressed: onAction,
          style: TextButton.styleFrom(
            visualDensity: VisualDensity.compact,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
          ),
          child: Text(actionLabel),
        ),
      ],
    );
  }

  Widget _buildAccountsList(ThemeData theme, BuildContext context) {
    if (accounts.isEmpty) {
      return _buildEmptyState(
        theme,
        Icons.account_balance_wallet_outlined,
        AppStrings.noAccountsYet,
      );
    }
    return Column(
      children: accounts.take(3).map((account) {
        final balance = _getAccountBalance(account.id);
        return Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Material(
            color: theme.colorScheme.secondaryContainer.withOpacity(0.55),
            borderRadius: BorderRadius.circular(20),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
              child: Row(
                children: [
                  Container(
                    width: 48,
                    height: 48,
                    decoration: BoxDecoration(
                      color: account.color.withOpacity(0.15),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Icon(account.icon, color: account.color, size: 24),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          account.name,
                          style: theme.textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        Text(
                          _accountTypeLabel(context, account.type),
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Text(
                    _formatCurrency(context, balance),
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      }).toList(),
    );
  }

  Widget _buildTransactionsList(
    ThemeData theme,
    BuildContext context,
    List<Transaction> latestTransactions,
  ) {
    if (latestTransactions.isEmpty) {
      return _buildEmptyState(
        theme,
        Icons.receipt_long_outlined,
        AppStrings.noTransactionsInPeriod,
      );
    }
    return Column(
      children: latestTransactions.map((transaction) {
        final category = _getCategoryById(transaction.categoryId);
        final account = _getAccountById(transaction.accountId);
        final isTransfer = _isTransferTransaction(transaction);
        final itemColor = isTransfer
            ? theme.colorScheme.primary
            : category.color;

        return Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Material(
            color: theme.colorScheme.secondaryContainer.withOpacity(0.55),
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
                            : (transaction.isIncome
                                  ? Colors.green
                                  : Colors.red),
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
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 32),
        child: Column(
          children: [
            Container(
              width: 64,
              height: 64,
              decoration: BoxDecoration(
                color: theme.colorScheme.secondaryContainer.withOpacity(0.5),
                borderRadius: BorderRadius.circular(20),
              ),
              child: Icon(
                icon,
                size: 32,
                color: theme.colorScheme.onSecondaryContainer,
              ),
            ),
            const SizedBox(height: 16),
            Text(
              label,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
