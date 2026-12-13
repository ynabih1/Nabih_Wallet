import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:wallet/constants/app_strings.dart';
import 'package:wallet/model.dart';
import 'package:wallet/theme/app_theme.dart';
import 'package:wallet/utils/input_formatters.dart';

class DebtsTab extends StatelessWidget {
  final String currency;
  final String currencySymbol;
  final List<DebtTransaction> debtTransactions;
  final List<Debt> debts;
  final Function(Debt) onAddDebt;
  final Function(String) onDeleteDebt;
  final Function(int oldIndex, int newIndex) onReorderDebts;
  final Function(DebtTransaction) onAddDebtTransaction;
  final Function(String) onDeleteDebtTransaction;

  const DebtsTab({
    super.key,
    required this.currency,
    required this.currencySymbol,
    required this.debtTransactions,
    required this.debts,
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
    final colorScheme = theme.colorScheme;
    final appColors = AppColors.of(context);

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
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
                      color: colorScheme.secondaryContainer,
                      borderRadius: BorderRadius.circular(24),
                    ),
                    child: Icon(
                      Symbols.credit_score_rounded,
                      size: 40,
                      color: colorScheme.onSecondaryContainer,
                    ),
                  ),
                  const SizedBox(height: 20),
                  Text(
                    AppStrings.noDebtsYet,
                    style: theme.textTheme.titleMedium?.copyWith(
                      color: colorScheme.onSurfaceVariant,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    AppStrings.addFirstDebt,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: colorScheme.onSurfaceVariant,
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
            icon: const Icon(Symbols.add_rounded, size: 20),
            label: Text(AppStrings.addDebt),
            style: FilledButton.styleFrom(
              minimumSize: const Size(double.infinity, 52),
              backgroundColor: appColors.secondaryContainerSolid,
              foregroundColor: colorScheme.onSecondaryContainer,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
            ),
          ),
        ] else ...[
          _buildTotalOverviewCard(context, theme),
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
                  balanceText: _formatCurrency(context, balance),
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
            icon: const Icon(Symbols.add_rounded, size: 20),
            label: Text(AppStrings.addDebt),
            style: FilledButton.styleFrom(
              minimumSize: const Size(double.infinity, 52),
              backgroundColor: appColors.secondaryContainerSolid,
              foregroundColor: colorScheme.onSecondaryContainer,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
            ),
          ),
        ],
        const SizedBox(height: 176),
      ],
    );
  }

  Widget _buildTotalOverviewCard(BuildContext context, ThemeData theme) {
    final colorScheme = theme.colorScheme;
    final appColors = AppColors.of(context);
    final progress = _totalOriginal > 0
        ? (_totalPaid / _totalOriginal).clamp(0.0, 1.0)
        : 0.0;

    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 4, 4, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            AppStrings.totalDebts,
            style: theme.textTheme.labelMedium?.copyWith(
              color: colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            _formatCurrency(context, _totalBalance),
            style: AppTypography.heroBalance(colorScheme.onSurface),
          ),
          const SizedBox(height: 6),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                AppStrings.format(AppStrings.acrossDebts, [
                  debts.length.toString(),
                ]),
                style: AppTypography.numeric(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: colorScheme.onSurfaceVariant,
                ),
              ),
              Text(
                '${AppStrings.paid}: ${_formatCurrency(context, _totalPaid)}',
                style: AppTypography.numeric(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: appColors.debtProgress,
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
              color: appColors.debtProgress,
              backgroundColor: colorScheme.surfaceContainerHighest,
            ),
          ),
        ],
      ),
    );
  }

  void _showDebtDetailsDialog(BuildContext context, Debt debt) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final appColors = AppColors.of(context);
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
            color: colorScheme.surface,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
          ),
          child: SafeArea(
            child: ListView(
              controller: scrollController,
              padding: const EdgeInsets.fromLTRB(22, 16, 22, 28),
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
                      width: 52,
                      height: 52,
                      decoration: BoxDecoration(
                        color: debt.color.withAlpha(0x24),
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: Icon(debt.icon, color: debt.color, size: 26),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            debt.name,
                            style: theme.textTheme.titleLarge?.copyWith(
                              fontSize: 18,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          Text(
                            _debtTypeLabel(debt.type),
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: colorScheme.onSurfaceVariant,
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
                          color: appColors.debtProgress.withAlpha(0x24),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Text(
                          AppStrings.paidOff,
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: appColors.debtProgress,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 18),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(18),
                  decoration: BoxDecoration(
                    color: balance <= 0
                        ? appColors.debtProgress.withAlpha(0x1A)
                        : appColors.expense.withAlpha(0x1A),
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
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: colorScheme.onSurfaceVariant,
                            ),
                          ),
                          Text(
                            '${(progress * 100).toStringAsFixed(0)}% ${AppStrings.paid}',
                            style: AppTypography.numeric(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: appColors.debtProgress,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text(
                        _formatCurrency(context, balance),
                        style: AppTypography.numeric(
                          fontSize: 30,
                          fontWeight: FontWeight.w800,
                          color: colorScheme.onSurface,
                        ),
                      ),
                      const SizedBox(height: 12),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(6),
                        child: LinearProgressIndicator(
                          value: progress,
                          minHeight: 6,
                          color: appColors.debtProgress,
                          backgroundColor: colorScheme.surface.withOpacity(0.6),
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
                        icon: Symbols.payments_rounded,
                        label: AppStrings.paid,
                        value: _formatCurrency(context, paid),
                        valueColor: appColors.debtProgress,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: _buildStatTile(
                        theme,
                        icon: Symbols.account_balance_wallet_rounded,
                        label: AppStrings.initial,
                        value: _formatCurrency(context, debt.initialAmount),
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
                        icon: const Icon(
                          Symbols.check_circle_rounded,
                          size: 18,
                        ),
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
                        icon: const Icon(Symbols.add_rounded, size: 18),
                        label: Text(AppStrings.addToDebt),
                        style: OutlinedButton.styleFrom(
                          padding: const EdgeInsets.symmetric(vertical: 14),
                          side: BorderSide(color: colorScheme.outline),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 22),
                Text(
                  AppStrings.paymentHistory,
                  style: AppTypography.sectionTitle(colorScheme.onSurface),
                ),
                const SizedBox(height: 10),
                if (records.isEmpty)
                  Container(
                    padding: const EdgeInsets.all(20),
                    decoration: BoxDecoration(
                      color: colorScheme.secondaryContainer,
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Center(
                      child: Text(
                        AppStrings.noPaymentsYet,
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ),
                  )
                else
                  ...records.map(
                    (tx) {
                      final txColor =
                          tx.isPayment ? appColors.income : appColors.expense;
                      final dateText = AppStrings.formatFullDate(
                        context,
                        tx.date,
                      );
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: Material(
                          color: colorScheme.secondaryContainer,
                          borderRadius: BorderRadius.circular(16),
                          child: ListTile(
                            leading: Container(
                              width: 40,
                              height: 40,
                              decoration: BoxDecoration(
                                color: txColor.withAlpha(0x24),
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Icon(
                                tx.isPayment
                                    ? Symbols.arrow_downward_rounded
                                    : Symbols.arrow_upward_rounded,
                                color: txColor,
                                size: 20,
                              ),
                            ),
                            title: Text(
                              _formatCurrency(
                                context,
                                tx.amount,
                                forceSign: tx.isPayment ? '-' : '+',
                              ),
                              style: AppTypography.numeric(
                                fontSize: 14.5,
                                fontWeight: FontWeight.w700,
                                color: txColor,
                              ),
                            ),
                            subtitle: Text(
                              tx.note.isNotEmpty
                                  ? '$dateText • ${tx.note}'
                                  : dateText,
                              style: AppTypography.numeric(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w500,
                                color: colorScheme.onSurfaceVariant,
                              ),
                            ),
                            trailing: IconButton(
                              icon: Icon(
                                Symbols.delete_rounded,
                                color: colorScheme.error,
                                size: 20,
                              ),
                              onPressed: () {
                                Navigator.pop(sheetCtx);
                                _confirmDeleteRecord(context, tx);
                              },
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                const SizedBox(height: 22),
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
                    icon: const Icon(Symbols.delete_rounded, size: 20),
                    label: Text(AppStrings.deleteDebt),
                    style: FilledButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 15),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                      ),
                      backgroundColor: colorScheme.errorContainer,
                      foregroundColor: colorScheme.onErrorContainer,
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
    final colorScheme = Theme.of(context).colorScheme;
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
              backgroundColor: colorScheme.error,
              foregroundColor: colorScheme.onError,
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
    final colorScheme = theme.colorScheme;
    final appColors = AppColors.of(context);
    final remaining = _getDebtBalance(debt.id);
    final amountController = TextEditingController();
    final noteController = TextEditingController();
    final displaySymbol = AppStrings.localizedCurrencySymbol(
      context,
      currency,
      currencySymbol,
    );
    DateTime selectedDate = DateTime.now();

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
            color: colorScheme.surface,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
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
                  isPayment ? AppStrings.recordPayment : AppStrings.addToDebt,
                  style: theme.textTheme.titleLarge?.copyWith(
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  '${debt.name} • ${AppStrings.remaining}: ${_formatCurrency(context, remaining)}',
                  style: AppTypography.numeric(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                    color: colorScheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 18),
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
                          autofocus: true,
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
                if (isPayment && remaining > 0) ...[
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 8,
                    children: [
                      ActionChip(
                        label: Text(
                          '25%',
                          style: AppTypography.numeric(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: colorScheme.onSurface,
                          ),
                        ),
                        onPressed: () => fillAmount(remaining * 0.25),
                      ),
                      ActionChip(
                        label: Text(
                          '50%',
                          style: AppTypography.numeric(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: colorScheme.onSurface,
                          ),
                        ),
                        onPressed: () => fillAmount(remaining * 0.5),
                      ),
                      ActionChip(
                        label: Text(AppStrings.fullAmount),
                        onPressed: () => fillAmount(remaining),
                      ),
                    ],
                  ),
                ],
                const SizedBox(height: 14),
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
                      color: colorScheme.secondaryContainer,
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          Symbols.calendar_today_rounded,
                          color: colorScheme.primary,
                          size: 18,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            AppStrings.formatFullDate(context, selectedDate),
                            style: AppTypography.numeric(
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                              color: colorScheme.onSurface,
                            ),
                          ),
                        ),
                        Icon(
                          Symbols.chevron_right_rounded,
                          size: 20,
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
                          final amount = double.tryParse(clean) ?? 0;
                          if (amount <= 0) return;

                          onAddDebtTransaction(
                            DebtTransaction(
                              id: DateTime.now()
                                  .millisecondsSinceEpoch
                                  .toString(),
                              debtId: debt.id,
                              amount: amount,
                              isPayment: isPayment,
                              date: selectedDate,
                              note: noteController.text.trim(),
                            ),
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
                          padding: const EdgeInsets.symmetric(vertical: 14),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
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
    final colorScheme = theme.colorScheme;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: colorScheme.secondaryContainer,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 16, color: colorScheme.onSurfaceVariant),
              const SizedBox(width: 4),
              Text(
                label,
                style: theme.textTheme.labelSmall?.copyWith(
                  color: colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            value,
            style: AppTypography.numeric(
              fontSize: 15,
              fontWeight: FontWeight.w800,
              color: valueColor ?? colorScheme.onSurface,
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
    final colorScheme = theme.colorScheme;
    final balance = _getDebtBalance(debt.id);

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        icon: Icon(
          Symbols.warning_rounded,
          color: colorScheme.error,
          size: 44,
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
                color: colorScheme.errorContainer.withOpacity(0.45),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Row(
                children: [
                  Icon(debt.icon, color: debt.color),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      debt.name,
                      style: AppTypography.cardTitle(colorScheme.onSurface),
                    ),
                  ),
                  Text(
                    _formatCurrency(context, balance),
                    style: AppTypography.numeric(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      color: colorScheme.error,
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
              backgroundColor: colorScheme.error,
              foregroundColor: colorScheme.onError,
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
    final displaySymbol = AppStrings.localizedCurrencySymbol(
      context,
      currency,
      currencySymbol,
    );
    DebtType selectedType = DebtType.personal;
    IconData selectedIcon = Symbols.payments_rounded;
    Color selectedColor = AppTheme.categoryTeal;

    const typeIcons = {
      DebtType.personal: Symbols.payments_rounded,
      DebtType.loan: Symbols.account_balance_rounded,
      DebtType.card: Symbols.credit_card_rounded,
      DebtType.installment: Symbols.receipt_long_rounded,
      DebtType.business: Symbols.business_rounded,
    };

    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final appColors = AppColors.of(context);

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheetCtx) => StatefulBuilder(
        builder: (context, setDialogState) => Container(
          decoration: BoxDecoration(
            color: colorScheme.surface,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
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
                  AppStrings.addDebt,
                  style: theme.textTheme.titleLarge?.copyWith(
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 18),
                TextField(
                  controller: nameController,
                  autofocus: true,
                  decoration: InputDecoration(
                    labelText: AppStrings.debtName,
                    filled: true,
                    fillColor: colorScheme.secondaryContainer,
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
                  style: AppTypography.numeric(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: colorScheme.onSurface,
                  ),
                  decoration: InputDecoration(
                    labelText: AppStrings.initialBalance,
                    prefixText: '$displaySymbol ',
                    filled: true,
                    fillColor: colorScheme.secondaryContainer,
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
                  style: theme.textTheme.labelMedium?.copyWith(
                    fontWeight: FontWeight.w800,
                    color: colorScheme.onSurface,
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
                  style: theme.textTheme.labelMedium?.copyWith(
                    fontWeight: FontWeight.w800,
                    color: colorScheme.onSurface,
                  ),
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 12,
                  runSpacing: 12,
                  children: AppTheme.debtPalette.map((color) {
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
                                  color: colorScheme.onSurface,
                                  width: 3,
                                )
                              : null,
                        ),
                        child: isSelected
                            ? Icon(
                                Symbols.check_rounded,
                                color: appColors.onColorSwatch,
                                size: 22,
                              )
                            : null,
                      ),
                    );
                  }).toList(),
                ),
                const SizedBox(height: 24),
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
                          final name = nameController.text.trim();
                          final clean = ThousandsSeparatorInputFormatter
                              .normalizeDigits(balanceController.text);
                          if (name.isEmpty || clean.isEmpty) return;
                          final initialAmount = double.tryParse(clean) ?? 0;
                          if (initialAmount <= 0) return;

                          onAddDebt(
                            Debt(
                              id: DateTime.now()
                                  .millisecondsSinceEpoch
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
                          padding: const EdgeInsets.symmetric(vertical: 14),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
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
  final String balanceText;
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
    required this.balanceText,
    required this.onTap,
    this.onQuickPay,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final appColors = AppColors.of(context);
    final progress = totalDue > 0 ? (paid / totalDue).clamp(0.0, 1.0) : 1.0;

    return Material(
      color: colorScheme.secondaryContainer,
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
                        Symbols.drag_indicator_rounded,
                        size: 20,
                        color: colorScheme.onSurfaceVariant.withOpacity(0.5),
                      ),
                    ),
                  ),
                  Container(
                    width: 48,
                    height: 48,
                    decoration: BoxDecoration(
                      color: debt.color.withAlpha(0x24),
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
                          style: AppTypography.cardTitle(colorScheme.onSurface),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '$typeLabel • ${AppStrings.format(AppStrings.paymentCount, [paymentCount.toString()])}',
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
                  const SizedBox(width: 8),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text(
                        balanceText,
                        style: AppTypography.numeric(
                          fontSize: 15,
                          fontWeight: FontWeight.w800,
                          color: balance <= 0
                              ? appColors.debtProgress
                              : colorScheme.onSurface,
                        ),
                      ),
                      const SizedBox(height: 4),
                      if (balance <= 0)
                        Text(
                          AppStrings.paidOff,
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: appColors.debtProgress,
                            fontWeight: FontWeight.w700,
                          ),
                        )
                      else if (onQuickPay != null)
                        SizedBox(
                          height: 28,
                          child: FilledButton.tonal(
                            onPressed: onQuickPay,
                            style: FilledButton.styleFrom(
                              backgroundColor:
                                  appColors.secondaryContainerSolid,
                              foregroundColor: colorScheme.onSecondaryContainer,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                              ),
                              visualDensity: VisualDensity.compact,
                              shape: const StadiumBorder(),
                            ),
                            child: Text(
                              AppStrings.pay,
                              style: const TextStyle(
                                fontFamily: AppTypography.textFamily,
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                              ),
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
                  color: appColors.debtProgress,
                  backgroundColor: colorScheme.surfaceContainerHighest,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
