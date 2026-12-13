import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:wallet/constants/app_strings.dart';
import 'package:wallet/model.dart';
import 'package:wallet/tab/debts.dart';
import 'package:wallet/tab/overview.dart';
import 'package:wallet/tab/settings.dart';
import 'package:wallet/tab/transactions.dart';
import 'package:wallet/theme/app_theme.dart';
import 'package:wallet/utils/input_formatters.dart';

class HomeScreen extends StatefulWidget {
  final String currency;
  final String currencySymbol;
  final DateTime finalDate;
  final List<Transaction> transactions;
  final List<Category> categories;
  final List<Debt> debts;
  final List<DebtTransaction> debtTransactions;
  final Function(Transaction) onAddTransaction;
  final Function(String) onDeleteTransaction;
  final Function(Transaction) onUpdateTransaction;
  final Function(Category) onAddCategory;
  final Function(Category) onUpdateCategory;
  final Function(String) onDeleteCategory;
  final Function(Debt) onAddDebt;
  final Function(String) onDeleteDebt;
  final Function(int oldIndex, int newIndex) onReorderDebts;
  final Function(DebtTransaction) onAddDebtTransaction;
  final Function(String) onDeleteDebtTransaction;
  final VoidCallback onReset;
  final Future<String> Function() onExportData;
  final Future<void> Function(String) onImportData;
  final bool? biometricEnabled;
  final Function(bool)? onBiometricChanged;
  final Function(DateTime)? onUpdateFinalDate;
  final DateTime? debugCurrentDate;
  final Function(DateTime)? onDebugDateChange;

  const HomeScreen({
    super.key,
    required this.currency,
    required this.currencySymbol,
    required this.finalDate,
    required this.transactions,
    required this.categories,
    required this.debts,
    required this.debtTransactions,
    required this.onAddTransaction,
    required this.onDeleteTransaction,
    required this.onUpdateTransaction,
    required this.onAddCategory,
    required this.onUpdateCategory,
    required this.onDeleteCategory,
    required this.onAddDebt,
    required this.onDeleteDebt,
    required this.onReorderDebts,
    required this.onAddDebtTransaction,
    required this.onDeleteDebtTransaction,
    required this.onReset,
    required this.onExportData,
    required this.onImportData,
    this.biometricEnabled,
    this.onBiometricChanged,
    this.onUpdateFinalDate,
    this.debugCurrentDate,
    this.onDebugDateChange,
  });

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  int _navIndex = 0;
  late PageController _pageController;
  final GlobalKey<TransactionsTabState> _transactionsTabKey =
      GlobalKey<TransactionsTabState>();
  bool _isFabExtended = true;
  double _lastScrollOffset = 0;
  static const double _scrollThreshold = 10.0;
  bool _dateExpiredDialogShown = false;

  @override
  void initState() {
    super.initState();
    _pageController = PageController(initialPage: _navIndex);
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  void _onVerticalScroll(bool shouldExtend) {
    if (_isFabExtended != shouldExtend) {
      setState(() {
        _isFabExtended = shouldExtend;
      });
    }
  }

  String get _currentTitle {
    switch (_navIndex) {
      case 0:
        return AppStrings.overview;
      case 1:
        return AppStrings.debts;
      case 2:
        return AppStrings.transactions;
      case 3:
        return AppStrings.settings;
      default:
        return AppStrings.appName;
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _checkFinalDate();
  }

  void _checkFinalDate() {
    if (_dateExpiredDialogShown) return;
    final now = widget.debugCurrentDate ?? DateTime.now();
    final finalDate = widget.finalDate;
    final today = DateTime(now.year, now.month, now.day);
    final deadline = DateTime(finalDate.year, finalDate.month, finalDate.day);

    if (today.isAfter(deadline)) {
      _dateExpiredDialogShown = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _showDateExpiredDialog();
      });
    }
  }

  void _showDateExpiredDialog() {
    final formattedDate =
        '${widget.finalDate.day}/${widget.finalDate.month}/${widget.finalDate.year}';

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => PopScope(
        canPop: false,
        child: AlertDialog(
          icon: Icon(
            Symbols.calendar_today_rounded,
            color: Theme.of(context).colorScheme.error,
            size: 44,
          ),
          title: Text(AppStrings.budgetPeriodEnded),
          content: Text(
            AppStrings.format(AppStrings.budgetEndedOn, [formattedDate]),
          ),
          actions: [
            TextButton(
              onPressed: () => SystemNavigator.pop(),
              child: Text(AppStrings.exitApp),
            ),
            FilledButton(
              onPressed: () => _showUpdateDateDialog(context),
              child: Text(AppStrings.setNewDate),
            ),
          ],
        ),
      ),
    );
  }

  void _showUpdateDateDialog(BuildContext dialogContext) {
    DateTime selectedDate = DateTime.now().add(const Duration(days: 30));

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => PopScope(
        canPop: false,
        child: StatefulBuilder(
          builder: (context, setState) {
            final formattedSelected =
                '${selectedDate.day}/${selectedDate.month}/${selectedDate.year}';

            return AlertDialog(
              title: Text(AppStrings.setNewEndDate),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    '${AppStrings.selected}: $formattedSelected',
                    style: AppTypography.numeric(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      color: Theme.of(context).colorScheme.onSurface,
                    ),
                  ),
                  const SizedBox(height: 16),
                  FilledButton.tonal(
                    onPressed: () async {
                      final picked = await showDatePicker(
                        context: context,
                        initialDate: selectedDate,
                        firstDate: DateTime.now(),
                        lastDate: DateTime.now().add(
                          const Duration(days: 3650),
                        ),
                      );
                      if (picked != null) {
                        setState(() => selectedDate = picked);
                      }
                    },
                    child: Text(AppStrings.chooseDate),
                  ),
                ],
              ),
              actions: [
                FilledButton(
                  onPressed: () {
                    _dateExpiredDialogShown = false;
                    widget.onUpdateFinalDate?.call(selectedDate);
                    Navigator.pop(context);
                    Navigator.pop(dialogContext);
                  },
                  child: Text(AppStrings.confirm),
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  void _onPageChanged(int index) {
    setState(() {
      _navIndex = index;
      _isFabExtended = true;
      _lastScrollOffset = 0;
    });
  }

  void _onNavTapped(int index) {
    _pageController.animateToPage(
      index,
      duration: const Duration(milliseconds: 280),
      curve: Curves.easeInOut,
    );
  }

  Widget _wrapScrollListener(Widget child) {
    return NotificationListener<ScrollNotification>(
      onNotification: (notification) {
        if (notification is ScrollUpdateNotification &&
            notification.metrics.axis == Axis.vertical) {
          final currentOffset = notification.metrics.pixels;
          if (currentOffset <= 10) {
            _onVerticalScroll(true);
            _lastScrollOffset = currentOffset;
            return false;
          }
          final delta = currentOffset - _lastScrollOffset;
          if (delta.abs() > _scrollThreshold) {
            final shouldExtend = delta < 0;
            if (!shouldExtend && currentOffset <= 30) {
              return false;
            }
            _onVerticalScroll(shouldExtend);
            _lastScrollOffset = currentOffset;
          }
        }
        return false;
      },
      child: child,
    );
  }

  @override
  Widget build(BuildContext context) {
    AppStrings.init(context);
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final appColors = AppColors.of(context);

    return Scaffold(
      backgroundColor: colorScheme.surface,
      body: NestedScrollView(
        headerSliverBuilder: (BuildContext context, bool innerBoxIsScrolled) {
          return [
            SliverAppBar(
              expandedHeight: 84.0,
              toolbarHeight: 54.0,
              floating: false,
              pinned: true,
              elevation: 0,
              scrolledUnderElevation: 0,
              backgroundColor: colorScheme.surface,
              foregroundColor: colorScheme.onSurface,
              surfaceTintColor: Colors.transparent,
              actions: _navIndex == 2
                  ? [
                      Padding(
                        padding: const EdgeInsetsDirectional.only(end: 12),
                        child: IconButton.filledTonal(
                          onPressed: () => _transactionsTabKey.currentState
                              ?.openPdfExportSheet(),
                          tooltip: AppStrings.exportPdf,
                          style: IconButton.styleFrom(
                            minimumSize: const Size(48, 48),
                            fixedSize: const Size(48, 48),
                            backgroundColor: appColors.secondaryContainerSolid,
                            foregroundColor: colorScheme.onSecondaryContainer,
                          ),
                          icon: const Icon(
                            Symbols.picture_as_pdf_rounded,
                            size: 22,
                          ),
                        ),
                      ),
                    ]
                  : null,
              flexibleSpace: LayoutBuilder(
                builder: (context, constraints) {
                  final topPadding = MediaQuery.of(context).padding.top;
                  const minHeight = 54.0;
                  const maxHeight = 84.0;
                  final current = constraints.biggest.height - topPadding;
                  final t = ((maxHeight - current) / (maxHeight - minHeight))
                      .clamp(0.0, 1.0);
                  final titleSize = lerpDouble(28.0, 20.0, t)!;
                  final bottomPad = lerpDouble(14.0, 12.0, t)!;
                  final showDivider = t > 0.7 || innerBoxIsScrolled;

                  return Container(
                    decoration: BoxDecoration(
                      color: colorScheme.surface,
                      border: Border(
                        bottom: BorderSide(
                          color: showDivider
                              ? appColors.headerCollapsedBorder
                              : Colors.transparent,
                          width: 1,
                        ),
                      ),
                    ),
                    padding: EdgeInsetsDirectional.only(
                      top: topPadding,
                      start: 20,
                      end: _navIndex == 2 ? 72 : 20,
                      bottom: bottomPad,
                    ),
                    alignment: AlignmentDirectional.bottomStart,
                    child: Text(
                      _currentTitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontFamily: AppTypography.textFamily,
                        fontSize: titleSize,
                        fontWeight: FontWeight.w800,
                        height: 1.15,
                        color: colorScheme.onSurface,
                      ),
                    ),
                  );
                },
              ),
            ),
          ];
        },
        body: PageView(
          controller: _pageController,
          onPageChanged: _onPageChanged,
          children: [
            _wrapScrollListener(
              OverviewTab(
                currency: widget.currency,
                currencySymbol: widget.currencySymbol,
                finalDate: widget.finalDate,
                transactions: widget.transactions,
                categories: widget.categories,
                onNavigateToTransactions: () => _onNavTapped(2),
                onDeleteTransaction: widget.onDeleteTransaction,
                onUpdateTransaction: widget.onUpdateTransaction,
                onUpdateFinalDate: widget.onUpdateFinalDate,
                debugCurrentDate: widget.debugCurrentDate,
                onDebugDateChange: widget.onDebugDateChange,
              ),
            ),
            _wrapScrollListener(
              DebtsTab(
                currency: widget.currency,
                currencySymbol: widget.currencySymbol,
                debtTransactions: widget.debtTransactions,
                debts: widget.debts,
                onAddDebt: widget.onAddDebt,
                onDeleteDebt: widget.onDeleteDebt,
                onReorderDebts: widget.onReorderDebts,
                onAddDebtTransaction: widget.onAddDebtTransaction,
                onDeleteDebtTransaction: widget.onDeleteDebtTransaction,
              ),
            ),
            _wrapScrollListener(
              TransactionsTab(
                key: _transactionsTabKey,
                currency: widget.currency,
                currencySymbol: widget.currencySymbol,
                transactions: widget.transactions,
                categories: widget.categories,
                onDeleteTransaction: widget.onDeleteTransaction,
                onUpdateTransaction: widget.onUpdateTransaction,
                onAddTransactionPressed: () =>
                    _showAddTransactionDialog(context),
              ),
            ),
            _wrapScrollListener(
              SettingsTab(
                onExportData: widget.onExportData,
                onImportData: (jsonData) async =>
                    await widget.onImportData(jsonData),
                onReset: widget.onReset,
                biometricEnabled: widget.biometricEnabled,
                onBiometricChanged: widget.onBiometricChanged,
                categories: widget.categories,
                onAddCategory: widget.onAddCategory,
                onUpdateCategory: widget.onUpdateCategory,
                onDeleteCategory: widget.onDeleteCategory,
              ),
            ),
          ],
        ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _showAddTransactionDialog(context),
        backgroundColor: colorScheme.primaryContainer,
        foregroundColor: colorScheme.onPrimaryContainer,
        elevation: 3,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        icon: const Icon(Symbols.add_rounded, size: 22),
        label: Text(
          AppStrings.addTransaction,
          style: const TextStyle(
            fontFamily: AppTypography.textFamily,
            fontSize: 14,
            fontWeight: FontWeight.w700,
          ),
        ),
        isExtended: _isFabExtended,
      ),
      extendBody: true,
      bottomNavigationBar: CustomFloatingNavBar(
        currentIndex: _navIndex,
        onTap: _onNavTapped,
      ),
    );
  }

  void _showAddTransactionDialog(BuildContext context) {
    final availableCategories = widget.categories
        .where((c) => c.name.trim().toLowerCase() != 'transfer')
        .toList();
    if (availableCategories.isEmpty) return;

    final amountController = TextEditingController();
    final noteController = TextEditingController();
    final displaySymbol = AppStrings.localizedCurrencySymbol(
      context,
      widget.currency,
      widget.currencySymbol,
    );
    final messenger = ScaffoldMessenger.of(context);

    bool isIncome = false;
    Category selectedCategory = availableCategories.firstWhere(
      (c) => c.isExpense,
      orElse: () => availableCategories.first,
    );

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
                    AppStrings.addTransaction,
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
                              hintStyle: AppTypography.numeric(
                                fontSize: 30,
                                fontWeight: FontWeight.w800,
                                color: colorScheme.onSurfaceVariant
                                    .withOpacity(0.35),
                              ),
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
                    children: filteredCats.map((category) {
                      final isSelected = selectedCategory.id == category.id;
                      return FilterChip(
                        selected: isSelected,
                        showCheckmark: false,
                        label: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              category.icon,
                              size: 16,
                              color: category.color,
                            ),
                            const SizedBox(width: 6),
                            Text(category.name),
                          ],
                        ),
                        onSelected: (selected) {
                          if (selected) {
                            setDialogState(() => selectedCategory = category);
                          }
                        },
                        backgroundColor: Colors.transparent,
                        selectedColor: appColors.secondaryContainerSolid,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                        side: isSelected
                            ? BorderSide.none
                            : BorderSide(color: colorScheme.outlineVariant),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 7,
                        ),
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 16),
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

                            widget.onAddTransaction(
                              Transaction(
                                id: DateTime.now()
                                    .millisecondsSinceEpoch
                                    .toString(),
                                amount: amount,
                                isIncome: isIncome,
                                date: DateTime.now(),
                                categoryId: selectedCategory.id,
                                note: noteController.text.trim(),
                              ),
                            );

                            Navigator.pop(sheetCtx);
                            messenger.showSnackBar(
                              SnackBar(
                                content: Text(AppStrings.transactionAdded),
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
                          child: Text(AppStrings.addTransaction),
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

class _NavItem extends StatelessWidget {
  final IconData icon;
  final String semanticLabel;
  final bool isSelected;
  final VoidCallback onTap;

  const _NavItem({
    required this.icon,
    required this.semanticLabel,
    required this.isSelected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return Expanded(
      child: Semantics(
        button: true,
        selected: isSelected,
        label: semanticLabel,
        child: GestureDetector(
          onTap: onTap,
          behavior: HitTestBehavior.opaque,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 220),
            curve: Curves.easeInOut,
            height: 44,
            decoration: BoxDecoration(
              color: isSelected
                  ? colorScheme.primaryContainer.withAlpha(0xB8)
                  : Colors.transparent,
              borderRadius: BorderRadius.circular(30),
            ),
            alignment: Alignment.center,
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 180),
              transitionBuilder: (child, animation) =>
                  ScaleTransition(scale: animation, child: child),
              child: Icon(
                icon,
                key: ValueKey(isSelected),
                fill: isSelected ? 1 : 0,
                weight: isSelected ? 500 : 450,
                grade: 0,
                opticalSize: 24,
                size: 22,
                color: isSelected
                    ? colorScheme.onPrimaryContainer
                    : colorScheme.onSurfaceVariant,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class CustomFloatingNavBar extends StatelessWidget {
  final int currentIndex;
  final Function(int) onTap;

  const CustomFloatingNavBar({
    super.key,
    required this.currentIndex,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final appColors = AppColors.of(context);

    return SafeArea(
      top: false,
      child: Container(
        margin: const EdgeInsets.only(left: 20, right: 20, bottom: 18),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(40),
          boxShadow: [
            BoxShadow(
              color: appColors.navBarShadow,
              blurRadius: 20,
              offset: const Offset(0, 6),
            ),
          ],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(40),
          child: BackdropFilter(
            filter: ImageFilter.blur(sigmaX: 26, sigmaY: 26),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              decoration: BoxDecoration(
                color: appColors.navBarBackground,
                borderRadius: BorderRadius.circular(40),
                border: Border.all(color: appColors.navBarBorder, width: 1),
              ),
              child: Row(
                children: [
                  _NavItem(
                    icon: Symbols.home_rounded,
                    semanticLabel: AppStrings.overview,
                    isSelected: currentIndex == 0,
                    onTap: () => onTap(0),
                  ),
                  const SizedBox(width: 4),
                  _NavItem(
                    icon: Symbols.credit_score_rounded,
                    semanticLabel: AppStrings.debts,
                    isSelected: currentIndex == 1,
                    onTap: () => onTap(1),
                  ),
                  const SizedBox(width: 4),
                  _NavItem(
                    icon: Symbols.receipt_long_rounded,
                    semanticLabel: AppStrings.transactions,
                    isSelected: currentIndex == 2,
                    onTap: () => onTap(2),
                  ),
                  const SizedBox(width: 4),
                  _NavItem(
                    icon: Symbols.settings_rounded,
                    semanticLabel: AppStrings.settings,
                    isSelected: currentIndex == 3,
                    onTap: () => onTap(3),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
