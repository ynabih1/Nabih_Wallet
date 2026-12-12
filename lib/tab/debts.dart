import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:wallet/constants/app_strings.dart';
import 'package:wallet/model.dart';
import 'package:wallet/utils/input_formatters.dart';

class DebtsTab extends StatelessWidget {
  final String currency;
  final String currencySymbol;
  final List<DebtTransaction> debtTransactions;
  final List<Debt> debts;
  final List<Account> accounts;
  final Function(Debt) onAddDebt;
  final Function(String) onDeleteDebt;
  final Function(int oldIndex, int newIndex) onReorderDebts;
  final Function(DebtTransaction, {String? debtName}) onAddDebtTransaction;
  final Function(String) onDeleteDebtTransaction;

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

  const DebtsTab({
    super.key,
    required this.currency,
    required this.currencySymbol,
    required this.debtTransactions,
    required this.debts,
    required this.accounts,
    required this.onAddDebt,
    required this.onDeleteDebt,
    required this.onReorderDebts,
    required this.onAddDebtTransaction,
    required this.onDeleteDebtTransaction,
  });

  double _getDebtBalance(String debtId) {
    final debt = debts.firstWhere((d) => d.id == debtId);
    double balance = debt.initialAmount;
    for (final t in debtTransactions.where((t) => t.debtId == debtId)) {
      balance += t.isPayment ? -t.amount : t.amount;
    }
    return balance < 0 ? 0 : balance;
  }

  List<DebtTransaction> _getDebtRecords(String debtId) {
    final list = debtTransactions.where((t) => t.debtId == debtId).toList()
      ..sort((a, b) => b.date.compareTo(a.date));
    return list;
  }

  double _getDebtPaid(String debtId) => debtTransactions
      .where((t) => t.debtId == debtId && t.isPayment)
      .fold(0.0, (s, t) => s + t.amount);

  double _getDebtAdded(String debtId) => debtTransactions
      .where((t) => t.debtId == debtId && !t.isPayment)
      .fold(0.0, (s, t) => s + t.amount);

  double get _totalBalance =>
      debts.fold(0.0, (sum, d) => sum + _getDebtBalance(d.id));

  double get _totalPaid =>
      debts.fold(0.0, (sum, d) => sum + _getDebtPaid(d.id));

  double get _totalOriginal => debts.fold(
    0.0,
    (sum, d) => sum + d.initialAmount + _getDebtAdded(d.id),
  );

  String _formatCurrency(double amount, {String? forceSign}) {
    final formatted = NumberFormat('#,##0', 'en_US').format(amount.abs());
    final sign = forceSign ?? (amount < 0 ? '-' : '');
    return '\u200E$sign$formatted\u200E $currencySymbol';
  }

  String _formatFullDate(BuildContext context, DateTime date) {
    final isAr = Localizations.maybeLocaleOf(context)?.languageCode == 'ar';
    if (isAr) {
      return '${date.day} ${_arabicMonths[date.month - 1]} ${date.year}';
    }
    return DateFormat('MMM d, y', 'en_US').format(date);
  }

  String _debtTypeLabel(DebtType type) {
    switch (type) {
      case DebtType.personal:
        return AppStrings.debtTypePersonal;
      case DebtType.loan:
        return AppStrings.debtTypeLoan;
      case DebtType.card:
        return AppStrings.debtTypeCard;
      case DebtType.installment:
        return AppStrings.debtTypeInstallment;
      case DebtType.business:
        return AppStrings.debtTypeBusiness;
    }
  }

  @override
  Widget build(BuildContext context) {
    AppStrings.init(context);
    final theme = Theme.of(context);

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
      children: [
        if (debts.isEmpty) ...[
          Center(
            child: Padding(
              padding: const EdgeInsets.all(40),
              child: Column(
                children: [
                  Container(
                    width: 80,
                    height: 80,
                    decoration: BoxDecoration(
                      color: theme.colorScheme.secondaryContainer.withOpacity(
                        0.5,
                      ),
                      borderRadius: BorderRadius.circular(24),
                    ),
                    child: Icon(
                      Icons.credit_score_outlined,
                      size: 40,
                      color: theme.colorScheme.onSecondaryContainer,
                    ),
                  ),
                  const SizedBox(height: 20),
                  Text(
                    AppStrings.noDebtsYet,
                    style: theme.textTheme.titleMedium?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    AppStrings.addFirstDebt,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                    textAlign: TextAlign.center,
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 8),
          FilledButton.tonalIcon(
            onPressed: () => _showAddDebtDialog(context),
            icon: const Icon(Icons.add, size: 20),
            label: Text(AppStrings.addDebt),
            style: FilledButton.styleFrom(
              minimumSize: const Size(double.infinity, 52),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
            ),
          ),
        ] else ...[
          _buildTotalOverviewCard(theme),
          const SizedBox(height: 12),
          ReorderableListView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            buildDefaultDragHandles: false,
            itemCount: debts.length,
            onReorder: (oldIndex, newIndex) {
              if (newIndex > oldIndex) newIndex--;
              onReorderDebts(oldIndex, newIndex);
            },
            proxyDecorator: (child, index, animation) => Material(
              color: Colors.transparent,
              borderRadius: BorderRadius.circular(20),
              child: child,
            ),
            itemBuilder: (context, index) {
              final debt = debts[index];
              final balance = _getDebtBalance(debt.id);
              final records = _getDebtRecords(debt.id);
              final paid = _getDebtPaid(debt.id);
              final added = _getDebtAdded(debt.id);
              final totalDue = debt.initialAmount + added;

              return Padding(
                key: ValueKey(debt.id),
                padding: const EdgeInsets.only(bottom: 10),
                child: _DebtCard(
                  debt: debt,
                  typeLabel: _debtTypeLabel(debt.type),
                  balance: balance,
                  paid: paid,
                  totalDue: totalDue,
                  paymentCount: records.length,
                  index: index,
                  formatCurrency: _formatCurrency,
                  onTap: () => _showDebtDetailsDialog(context, debt),
                  onQuickPay: balance > 0
                      ? () => _showRecordEntryDialog(
                          context,
                          debt,
                          isPayment: true,
                        )
                      : null,
                ),
              );
            },
          ),
          const SizedBox(height: 8),
          FilledButton.tonalIcon(
            onPressed: () => _showAddDebtDialog(context),
            icon: const Icon(Icons.add, size: 20),
            label: Text(AppStrings.addDebt),
            style: FilledButton.styleFrom(
              minimumSize: const Size(double.infinity, 52),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
            ),
          ),
        ],
        const SizedBox(height: 100),
      ],
    );
  }

  Widget _buildTotalOverviewCard(ThemeData theme) {
    final progress = _totalOriginal > 0
        ? (_totalPaid / _totalOriginal).clamp(0.0, 1.0)
        : 0.0;

    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 8, 4, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            AppStrings.totalDebts,
            style: theme.textTheme.labelLarge?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            _formatCurrency(_totalBalance),
            style: theme.textTheme.displaySmall?.copyWith(
              fontWeight: FontWeight.w700,
              color: theme.colorScheme.onSurface,
              height: 1.1,
            ),
          ),
          const SizedBox(height: 6),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                AppStrings.format(AppStrings.acrossDebts, [
                  debts.length.toString(),
                ]),
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
              Text(
                '${AppStrings.paid}: ${_formatCurrency(_totalPaid)}',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: Colors.green,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: LinearProgressIndicator(
              value: progress,
              minHeight: 6,
              color: Colors.green,
              backgroundColor: theme.colorScheme.surfaceContainerHighest,
            ),
          ),
        ],
      ),
    );
  }

  void _showDebtDetailsDialog(BuildContext context, Debt debt) {
    final theme = Theme.of(context);
    final balance = _getDebtBalance(debt.id);
    final records = _getDebtRecords(debt.id);
    final paid = _getDebtPaid(debt.id);
    final added = _getDebtAdded(debt.id);
    final totalDue = debt.initialAmount + added;
    final progress = totalDue > 0 ? (paid / totalDue).clamp(0.0, 1.0) : 1.0;

    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (sheetCtx) => DraggableScrollableSheet(
        initialChildSize: 0.8,
        minChildSize: 0.5,
        maxChildSize: 0.95,
        expand: false,
        builder: (context, scrollController) => Container(
          decoration: BoxDecoration(
            color: theme.colorScheme.surface,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
          ),
          child: SafeArea(
            child: ListView(
              controller: scrollController,
              padding: const EdgeInsets.all(24),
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
                Row(
                  children: [
                    Container(
                      width: 56,
                      height: 56,
                      decoration: BoxDecoration(
                        color: debt.color.withOpacity(0.12),
                        borderRadius: BorderRadius.circular(18),
                      ),
                      child: Icon(debt.icon, color: debt.color, size: 28),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            debt.name,
                            style: theme.textTheme.titleLarge?.copyWith(
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          Text(
                            _debtTypeLabel(debt.type),
                            style: theme.textTheme.bodyMedium?.copyWith(
                              color: theme.colorScheme.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (balance <= 0)
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 5,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.green.withOpacity(0.15),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Text(
                          AppStrings.paidOff,
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: Colors.green,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 20),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    color: balance <= 0
                        ? Colors.green.withOpacity(0.1)
                        : Colors.red.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            AppStrings.remaining,
                            style: theme.textTheme.bodyMedium?.copyWith(
                              color: theme.colorScheme.onSurfaceVariant,
                            ),
                          ),
                          Text(
                            '${(progress * 100).toStringAsFixed(0)}% ${AppStrings.paid}',
                            style: theme.textTheme.labelMedium?.copyWith(
                              color: Colors.green,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Text(
                        _formatCurrency(balance),
                        style: theme.textTheme.displaySmall?.copyWith(
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 12),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(6),
                        child: LinearProgressIndicator(
                          value: progress,
                          minHeight: 7,
                          color: Colors.green,
                          backgroundColor: theme.colorScheme.surface
                              .withOpacity(0.6),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: _buildStatTile(
                        theme,
                        icon: Icons.payments_outlined,
                        label: AppStrings.paid,
                        value: _formatCurrency(paid),
                        valueColor: Colors.green,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: _buildStatTile(
                        theme,
                        icon: Icons.account_balance_wallet_outlined,
                        label: AppStrings.initial,
                        value: _formatCurrency(debt.initialAmount),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    Expanded(
                      child: FilledButton.icon(
                        onPressed: () {
                          Navigator.pop(sheetCtx);
                          _showRecordEntryDialog(
                            context,
                            debt,
                            isPayment: true,
                          );
                        },
                        icon: const Icon(Icons.check_circle_outline, size: 18),
                        label: Text(AppStrings.recordPayment),
                        style: FilledButton.styleFrom(
                          padding: const EdgeInsets.symmetric(vertical: 14),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () {
                          Navigator.pop(sheetCtx);
                          _showRecordEntryDialog(
                            context,
                            debt,
                            isPayment: false,
                          );
                        },
                        icon: const Icon(Icons.add, size: 18),
                        label: Text(AppStrings.addToDebt),
                        style: OutlinedButton.styleFrom(
                          padding: const EdgeInsets.symmetric(vertical: 14),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 24),
                Text(
                  AppStrings.paymentHistory,
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 10),
                if (records.isEmpty)
                  Container(
                    padding: const EdgeInsets.all(20),
                    decoration: BoxDecoration(
                      color: theme.colorScheme.secondaryContainer.withOpacity(
                        0.35,
                      ),
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Center(
                      child: Text(
                        AppStrings.noPaymentsYet,
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ),
                  )
                else
                  ...records.map(
                    (tx) => Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Material(
                        color: theme.colorScheme.secondaryContainer.withOpacity(
                          0.4,
                        ),
                        borderRadius: BorderRadius.circular(16),
                        child: ListTile(
                          leading: Container(
                            width: 40,
                            height: 40,
                            decoration: BoxDecoration(
                              color: (tx.isPayment ? Colors.green : Colors.red)
                                  .withOpacity(0.12),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Icon(
                              tx.isPayment
                                  ? Icons.arrow_downward_rounded
                                  : Icons.arrow_upward_rounded,
                              color: tx.isPayment ? Colors.green : Colors.red,
                              size: 20,
                            ),
                          ),
                          title: Text(
                            _formatCurrency(
                              tx.amount,
                              forceSign: tx.isPayment ? '-' : '+',
                            ),
                            style: theme.textTheme.titleSmall?.copyWith(
                              fontWeight: FontWeight.bold,
                              color: tx.isPayment ? Colors.green : Colors.red,
                            ),
                          ),
                          subtitle: Text(
                            tx.note.isNotEmpty
                                ? '${_formatFullDate(context, tx.date)} • ${tx.note}'
                                : _formatFullDate(context, tx.date),
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: theme.colorScheme.onSurfaceVariant,
                            ),
                          ),
                          trailing: IconButton(
                            icon: Icon(
                              Icons.delete_outline,
                              color: theme.colorScheme.error,
                              size: 20,
                            ),
                            onPressed: () {
                              Navigator.pop(sheetCtx);
                              _confirmDeleteRecord(context, tx);
                            },
                          ),
                        ),
                      ),
                    ),
                  ),
                const SizedBox(height: 24),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    onPressed: () {
                      Navigator.pop(sheetCtx);
                      _showDeleteConfirmationDialog(
                        context,
                        debt,
                        records.length,
                      );
                    },
                    icon: const Icon(Icons.delete_outline),
                    label: Text(AppStrings.deleteDebt),
                    style: FilledButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 16),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                      ),
                      backgroundColor: theme.colorScheme.errorContainer,
                      foregroundColor: theme.colorScheme.onErrorContainer,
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

  void _confirmDeleteRecord(BuildContext context, DebtTransaction tx) {
    final theme = Theme.of(context);
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(AppStrings.deletePayment),
        content: Text(AppStrings.deletePaymentConfirm),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(AppStrings.cancel),
          ),
          FilledButton(
            onPressed: () {
              onDeleteDebtTransaction(tx.id);
              Navigator.pop(ctx);
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text(AppStrings.paymentDeleted),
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

  void _showRecordEntryDialog(
    BuildContext context,
    Debt debt, {
    required bool isPayment,
  }) {
    final theme = Theme.of(context);
    final remaining = _getDebtBalance(debt.id);
    final amountController = TextEditingController();
    final noteController = TextEditingController();
    DateTime selectedDate = DateTime.now();
    bool deductFromAccount = false;
    Account? selectedAccount = accounts.isNotEmpty ? accounts.first : null;

    void fillAmount(double value) {
      final rounded = value.round();
      amountController.text = NumberFormat('#,##0', 'en_US').format(rounded);
    }

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheetCtx) => StatefulBuilder(
        builder: (context, setModalState) => Container(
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
                  isPayment ? AppStrings.recordPayment : AppStrings.addToDebt,
                  style: theme.textTheme.headlineSmall?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  '${debt.name} • ${AppStrings.remaining}: ${_formatCurrency(remaining)}',
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 20),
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
                          autofocus: true,
                          keyboardType: TextInputType.number,
                          style: theme.textTheme.displaySmall?.copyWith(
                            fontWeight: FontWeight.bold,
                          ),
                          decoration: InputDecoration(
                            border: InputBorder.none,
                            hintText: '0',
                            prefixText: '$currencySymbol ',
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
                if (isPayment && remaining > 0) ...[
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 8,
                    children: [
                      ActionChip(
                        label: const Text('25%'),
                        onPressed: () => fillAmount(remaining * 0.25),
                      ),
                      ActionChip(
                        label: const Text('50%'),
                        onPressed: () => fillAmount(remaining * 0.5),
                      ),
                      ActionChip(
                        label: Text(AppStrings.fullAmount),
                        onPressed: () => fillAmount(remaining),
                      ),
                    ],
                  ),
                ],
                const SizedBox(height: 16),
                InkWell(
                  onTap: () async {
                    final picked = await showDatePicker(
                      context: context,
                      initialDate: selectedDate,
                      firstDate: DateTime(2020),
                      lastDate: DateTime.now().add(const Duration(days: 365)),
                    );
                    if (picked != null) {
                      setModalState(() => selectedDate = picked);
                    }
                  },
                  borderRadius: BorderRadius.circular(14),
                  child: Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: theme.colorScheme.secondaryContainer.withOpacity(
                        0.4,
                      ),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          Icons.calendar_today,
                          color: theme.colorScheme.primary,
                          size: 18,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            _formatFullDate(context, selectedDate),
                            style: theme.textTheme.bodyMedium,
                          ),
                        ),
                        const Icon(Icons.chevron_right, size: 20),
                      ],
                    ),
                  ),
                ),
                if (isPayment && accounts.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(AppStrings.deductFromAccount),
                    value: deductFromAccount,
                    onChanged: (v) =>
                        setModalState(() => deductFromAccount = v),
                  ),
                  if (deductFromAccount)
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: accounts.map((acc) {
                        final isSelected = selectedAccount?.id == acc.id;
                        return FilterChip(
                          selected: isSelected,
                          label: Text(acc.name),
                          avatar: Icon(acc.icon, size: 16, color: acc.color),
                          onSelected: (s) {
                            if (s) {
                              setModalState(() => selectedAccount = acc);
                            }
                          },
                        );
                      }).toList(),
                    ),
                ],
                const SizedBox(height: 12),
                TextField(
                  controller: noteController,
                  decoration: InputDecoration(
                    labelText: AppStrings.noteOptional,
                    filled: true,
                    fillColor: theme.colorScheme.secondaryContainer.withOpacity(
                      0.4,
                    ),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide: BorderSide.none,
                    ),
                    prefixIcon: Icon(
                      Icons.note_outlined,
                      color: theme.colorScheme.primary,
                    ),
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
                          final amount = double.tryParse(clean) ?? 0;
                          if (amount <= 0) return;

                          onAddDebtTransaction(
                            DebtTransaction(
                              id: DateTime.now().millisecondsSinceEpoch
                                  .toString(),
                              debtId: debt.id,
                              amount: amount,
                              isPayment: isPayment,
                              date: selectedDate,
                              note: noteController.text.trim(),
                              accountId: (isPayment && deductFromAccount)
                                  ? selectedAccount?.id
                                  : null,
                            ),
                            debtName: debt.name,
                          );
                          Navigator.pop(sheetCtx);
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text(
                                isPayment
                                    ? AppStrings.paymentRecorded
                                    : AppStrings.amountAdded,
                              ),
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
                        child: Text(
                          isPayment
                              ? AppStrings.recordPayment
                              : AppStrings.addToDebt,
                        ),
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

  Widget _buildStatTile(
    ThemeData theme, {
    required IconData icon,
    required String label,
    required String value,
    Color? valueColor,
  }) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: theme.colorScheme.secondaryContainer.withOpacity(0.5),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 16, color: theme.colorScheme.onSurfaceVariant),
              const SizedBox(width: 4),
              Text(
                label,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            value,
            style: theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.bold,
              color: valueColor,
            ),
          ),
        ],
      ),
    );
  }

  void _showDeleteConfirmationDialog(
    BuildContext context,
    Debt debt,
    int recordCount,
  ) {
    final theme = Theme.of(context);
    final balance = _getDebtBalance(debt.id);

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        icon: Icon(
          Icons.warning_rounded,
          color: theme.colorScheme.error,
          size: 48,
        ),
        title: Text(AppStrings.deleteDebtQuestion),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              recordCount > 0
                  ? AppStrings.format(
                      AppStrings.deleteDebtWithPaymentsWarning,
                      [recordCount.toString()],
                    )
                  : AppStrings.deleteDebtConfirm,
            ),
            const SizedBox(height: 14),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: theme.colorScheme.errorContainer.withOpacity(0.4),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Row(
                children: [
                  Icon(debt.icon, color: debt.color),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      debt.name,
                      style: theme.textTheme.bodyLarge?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  Text(
                    _formatCurrency(balance),
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.bold,
                      color: theme.colorScheme.error,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(AppStrings.cancel),
          ),
          FilledButton(
            onPressed: () {
              onDeleteDebt(debt.id);
              Navigator.pop(ctx);
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text(
                    recordCount > 0
                        ? AppStrings.format(AppStrings.debtAndPaymentsDeleted, [
                            recordCount.toString(),
                          ])
                        : AppStrings.debtDeleted,
                  ),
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

  void _showAddDebtDialog(BuildContext context) {
    final nameController = TextEditingController();
    final balanceController = TextEditingController();
    DebtType selectedType = DebtType.personal;
    IconData selectedIcon = Icons.payments;
    Color selectedColor = Colors.teal;

    const typeIcons = {
      DebtType.personal: Icons.payments,
      DebtType.loan: Icons.account_balance,
      DebtType.card: Icons.credit_card,
      DebtType.installment: Icons.receipt_long,
      DebtType.business: Icons.business,
    };

    const colors = [
      Colors.teal,
      Colors.blue,
      Colors.purple,
      Colors.orange,
      Colors.green,
      Colors.pink,
      Colors.red,
      Colors.indigo,
    ];

    final theme = Theme.of(context);

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheetCtx) => StatefulBuilder(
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
                  AppStrings.addDebt,
                  style: theme.textTheme.headlineSmall?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 20),
                TextField(
                  controller: nameController,
                  autofocus: true,
                  decoration: InputDecoration(
                    labelText: AppStrings.debtName,
                    filled: true,
                    fillColor: theme.colorScheme.secondaryContainer.withOpacity(
                      0.5,
                    ),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide: BorderSide.none,
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                TextField(
                  controller: balanceController,
                  keyboardType: TextInputType.number,
                  decoration: InputDecoration(
                    labelText: AppStrings.initialBalance,
                    prefixText: '$currencySymbol ',
                    filled: true,
                    fillColor: theme.colorScheme.secondaryContainer.withOpacity(
                      0.5,
                    ),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide: BorderSide.none,
                    ),
                  ),
                  inputFormatters: [ThousandsSeparatorInputFormatter()],
                ),
                const SizedBox(height: 18),
                Text(
                  AppStrings.debtType,
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: DebtType.values.map((type) {
                    return ChoiceChip(
                      label: Text(_debtTypeLabel(type)),
                      avatar: Icon(typeIcons[type], size: 18),
                      selected: selectedType == type,
                      onSelected: (_) {
                        setDialogState(() {
                          selectedType = type;
                          selectedIcon = typeIcons[type]!;
                        });
                      },
                    );
                  }).toList(),
                ),
                const SizedBox(height: 18),
                Text(
                  AppStrings.color,
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 12,
                  runSpacing: 12,
                  children: colors.map((color) {
                    final isSelected = selectedColor == color;
                    return InkWell(
                      onTap: () => setDialogState(() => selectedColor = color),
                      borderRadius: BorderRadius.circular(20),
                      child: Container(
                        width: 42,
                        height: 42,
                        decoration: BoxDecoration(
                          color: color,
                          shape: BoxShape.circle,
                          border: isSelected
                              ? Border.all(
                                  color: theme.colorScheme.primary,
                                  width: 3,
                                )
                              : null,
                        ),
                        child: isSelected
                            ? const Icon(
                                Icons.check,
                                color: Colors.white,
                                size: 22,
                              )
                            : null,
                      ),
                    );
                  }).toList(),
                ),
                const SizedBox(height: 28),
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
                          final name = nameController.text.trim();
                          final clean = ThousandsSeparatorInputFormatter
                              .normalizeDigits(balanceController.text);
                          if (name.isEmpty || clean.isEmpty) return;
                          final initialAmount = double.tryParse(clean) ?? 0;
                          if (initialAmount <= 0) return;

                          onAddDebt(
                            Debt(
                              id: DateTime.now().millisecondsSinceEpoch
                                  .toString(),
                              name: name,
                              type: selectedType,
                              initialAmount: initialAmount,
                              icon: selectedIcon,
                              color: selectedColor,
                            ),
                          );
                          Navigator.pop(sheetCtx);
                        },
                        style: FilledButton.styleFrom(
                          padding: const EdgeInsets.symmetric(vertical: 16),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ),
                        child: Text(AppStrings.addDebt),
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

class _DebtCard extends StatelessWidget {
  final Debt debt;
  final String typeLabel;
  final double balance;
  final double paid;
  final double totalDue;
  final int paymentCount;
  final int index;
  final String Function(double) formatCurrency;
  final VoidCallback onTap;
  final VoidCallback? onQuickPay;

  const _DebtCard({
    required this.debt,
    required this.typeLabel,
    required this.balance,
    required this.paid,
    required this.totalDue,
    required this.paymentCount,
    required this.index,
    required this.formatCurrency,
    required this.onTap,
    this.onQuickPay,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final progress = totalDue > 0 ? (paid / totalDue).clamp(0.0, 1.0) : 1.0;

    return Material(
      color: theme.colorScheme.secondaryContainer.withOpacity(0.5),
      borderRadius: BorderRadius.circular(20),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            children: [
              Row(
                children: [
                  ReorderableDragStartListener(
                    index: index,
                    child: Padding(
                      padding: const EdgeInsetsDirectional.only(end: 8),
                      child: Icon(
                        Icons.drag_indicator,
                        size: 20,
                        color: theme.colorScheme.onSurfaceVariant.withOpacity(
                          0.5,
                        ),
                      ),
                    ),
                  ),
                  Container(
                    width: 46,
                    height: 46,
                    decoration: BoxDecoration(
                      color: debt.color.withOpacity(0.15),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Icon(debt.icon, color: debt.color, size: 22),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          debt.name,
                          style: theme.textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        Text(
                          '$typeLabel • ${AppStrings.format(AppStrings.paymentCount, [paymentCount.toString()])}',
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text(
                        formatCurrency(balance),
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                          color: balance <= 0
                              ? Colors.green
                              : theme.colorScheme.onSurface,
                        ),
                      ),
                      const SizedBox(height: 4),
                      if (balance <= 0)
                        Text(
                          AppStrings.paidOff,
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: Colors.green,
                            fontWeight: FontWeight.bold,
                          ),
                        )
                      else if (onQuickPay != null)
                        SizedBox(
                          height: 30,
                          child: FilledButton.tonal(
                            onPressed: onQuickPay,
                            style: FilledButton.styleFrom(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                              ),
                              visualDensity: VisualDensity.compact,
                            ),
                            child: Text(
                              AppStrings.pay,
                              style: const TextStyle(fontSize: 12),
                            ),
                          ),
                        ),
                    ],
                  ),
                ],
              ),
              const SizedBox(height: 10),
              ClipRRect(
                borderRadius: BorderRadius.circular(4),
                child: LinearProgressIndicator(
                  value: progress,
                  minHeight: 5,
                  color: Colors.green,
                  backgroundColor: theme.colorScheme.surfaceContainerHighest,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
