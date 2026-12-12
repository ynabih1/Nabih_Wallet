import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import 'package:wallet/constants/app_strings.dart';
import 'package:wallet/manager/language_manager.dart';
import 'package:wallet/model.dart';
import 'package:wallet/utils/input_formatters.dart';

class _OnboardingStrings {
  final bool isAr;
  const _OnboardingStrings(this.isAr);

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

  factory _OnboardingStrings.of(BuildContext context) {
    final code = Localizations.maybeLocaleOf(context)?.languageCode ?? 'ar';
    return _OnboardingStrings(code == 'ar');
  }

  String accountTypeLabel(AccountType type) {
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

  String formatDate(DateTime date) {
    if (isAr) {
      return '${date.day} ${_arabicMonths[date.month - 1]} ${date.year}';
    }
    return DateFormat('EEEE, MMM d, y', 'en_US').format(date);
  }

  String get welcomeTitle =>
      isAr ? 'مرحباً بك في\nNabih Wallet' : 'Welcome to\nNabih Wallet';
  String get welcomeDesc => isAr
      ? 'نظّم مصروفاتك، حساباتك، وديونك بذكاء ووضوح كامل في مكان واحد.'
      : 'Manage your expenses, accounts, and debts smartly in one place.';
  String get featureBudget => isAr ? 'ميزانية يومية ذكية' : 'Smart Daily Budget';
  String get featureDebts =>
      isAr ? 'متابعة الديون والدفعات' : 'Debts & Payments Tracking';
  String get featurePdf =>
      isAr ? 'تصدير تقارير PDF احترافية' : 'Professional PDF Reports';

  String get selectCurrency => isAr ? 'اختر العملة' : 'Select Currency';
  String get chooseCurrencyDesc => isAr
      ? 'اختر العملة الرئيسية التي تستخدمها في مصروفاتك'
      : 'Choose the main currency for your expenses';

  String get addAccounts => isAr ? 'أضف حساباتك' : 'Add Your Accounts';
  String get accountsDesc => isAr
      ? 'ميزانيتك الإجمالية هي مجموع أرصدة حساباتك (يمكنك تعديلها لاحقاً)'
      : 'Your total budget will be the sum of your account balances';
  String get addAtLeastOne => isAr
      ? 'أضف حساباً واحداً على الأقل للمتابعة'
      : 'Add at least one account to continue';

  String get budgetPeriod => isAr ? 'فترة الميزانية' : 'Budget Period';
  String get budgetPeriodDesc => isAr
      ? 'متى تريد أن تنتهي فترة هذه الميزانية؟'
      : 'When should this budget period end?';
  String get endDate => isAr ? 'تاريخ الانتهاء' : 'End Date';
  String get selectDate => isAr ? 'اختر التاريخ' : 'Select Date';
  String get days7 => isAr ? '7 أيام' : '7 Days';
  String get days15 => isAr ? '15 يوماً' : '15 Days';
  String get days30 => isAr ? '30 يوماً' : '30 Days';
  String get endOfMonth => isAr ? 'نهاية الشهر' : 'End of Month';
  String daysFromNow(int days) =>
      isAr ? 'بعد $days يوماً من الآن' : '$days days from now';

  String get back => isAr ? 'السابق' : 'Back';
  String get next => isAr ? 'التالي' : 'Next';
  String get getStarted => isAr ? 'ابدأ الآن' : 'Get Started';
  String get skip => isAr ? 'تخطي' : 'Skip';
  String get defaultWalletName => isAr ? 'المحفظة' : 'Wallet';
}

class OnboardingFlow extends StatefulWidget {
  final Function(
    String currency,
    String symbol,
    double totalBudget,
    DateTime finalDate,
    List<Account> accounts,
  )
  onComplete;

  const OnboardingFlow({super.key, required this.onComplete});

  @override
  State<OnboardingFlow> createState() => _OnboardingFlowState();
}

class _OnboardingFlowState extends State<OnboardingFlow> {
  final PageController _pageController = PageController();
  int _currentPage = 0;

  String _selectedCurrency = 'EGP';
  String _selectedSymbol = 'ج.م';
  DateTime? _selectedDate = DateTime.now().add(const Duration(days: 30));
  final List<Account> _accounts = [];

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  void _finishOnboarding(_OnboardingStrings s) {
    final finalAccounts = _accounts.isNotEmpty
        ? List<Account>.from(_accounts)
        : [
            Account(
              id: 'default_wallet',
              name: s.defaultWalletName,
              type: AccountType.wallet,
              initialBalance: 0,
              icon: Icons.account_balance_wallet,
              color: Colors.teal,
            ),
          ];

    final totalBudget = finalAccounts.fold<double>(
      0.0,
      (sum, account) => sum + account.initialBalance,
    );

    widget.onComplete(
      _selectedCurrency,
      _selectedSymbol,
      totalBudget,
      _selectedDate ?? DateTime.now().add(const Duration(days: 30)),
      finalAccounts,
    );
  }

  void _nextPage(_OnboardingStrings s) {
    if (_currentPage < 3) {
      _pageController.animateToPage(
        _currentPage + 1,
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeInOut,
      );
    } else {
      _finishOnboarding(s);
    }
  }

  void _previousPage() {
    if (_currentPage > 0) {
      _pageController.animateToPage(
        _currentPage - 1,
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeInOut,
      );
    }
  }

  bool get _canProceed {
    switch (_currentPage) {
      case 0:
      case 1:
        return true;
      case 2:
        return _accounts.isNotEmpty;
      case 3:
        return _selectedDate != null;
      default:
        return false;
    }
  }

  @override
  Widget build(BuildContext context) {
    AppStrings.init(context);
    final s = _OnboardingStrings.of(context);
    final theme = Theme.of(context);

    return Scaffold(
      backgroundColor: theme.colorScheme.surface,
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 14, 20, 8),
              child: Row(
                children: [
                  Expanded(
                    child: Row(
                      children: List.generate(4, (index) {
                        final isActive = _currentPage == index;
                        final isDone = index < _currentPage;
                        return AnimatedContainer(
                          duration: const Duration(milliseconds: 280),
                          margin: const EdgeInsetsDirectional.only(end: 6),
                          width: isActive ? 32 : 8,
                          height: 8,
                          decoration: BoxDecoration(
                            color: isActive || isDone
                                ? theme.colorScheme.primary
                                : theme.colorScheme.surfaceContainerHighest,
                            borderRadius: BorderRadius.circular(4),
                          ),
                        );
                      }),
                    ),
                  ),
                  TextButton(
                    onPressed: () => _finishOnboarding(s),
                    child: Text(s.skip),
                  ),
                ],
              ),
            ),
            Expanded(
              child: PageView(
                controller: _pageController,
                physics: const NeverScrollableScrollPhysics(),
                onPageChanged: (page) => setState(() => _currentPage = page),
                children: [
                  _WelcomePage(strings: s),
                  _CurrencyPage(
                    strings: s,
                    selectedCurrency: _selectedCurrency,
                    onCurrencySelected: (code, symbol) {
                      setState(() {
                        _selectedCurrency = code;
                        _selectedSymbol = symbol;
                      });
                    },
                  ),
                  _AccountsPage(
                    strings: s,
                    accounts: _accounts,
                    selectedCurrency: _selectedCurrency,
                    selectedSymbol: _selectedSymbol,
                    onAccountsChanged: (list) {
                      setState(() {
                        _accounts
                          ..clear()
                          ..addAll(list);
                      });
                    },
                  ),
                  _DatePage(
                    strings: s,
                    selectedDate: _selectedDate,
                    onDateSelected: (date) =>
                        setState(() => _selectedDate = date),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(20),
              child: Row(
                children: [
                  if (_currentPage > 0) ...[
                    Expanded(
                      child: OutlinedButton(
                        onPressed: _previousPage,
                        style: OutlinedButton.styleFrom(
                          padding: const EdgeInsets.symmetric(vertical: 16),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(16),
                          ),
                        ),
                        child: Text(s.back),
                      ),
                    ),
                    const SizedBox(width: 12),
                  ],
                  Expanded(
                    flex: _currentPage > 0 ? 2 : 1,
                    child: FilledButton(
                      onPressed: _canProceed ? () => _nextPage(s) : null,
                      style: FilledButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 16),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16),
                        ),
                      ),
                      child: Text(
                        _currentPage == 3 ? s.getStarted : s.next,
                        style: const TextStyle(fontWeight: FontWeight.w600),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _WelcomePage extends StatelessWidget {
  final _OnboardingStrings strings;

  const _WelcomePage({required this.strings});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final langManager = Provider.of<LanguageManager>(context);

    return SingleChildScrollView(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Container(
                width: 72,
                height: 72,
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [Color(0xFF1A6BFF), Color(0xFF062375)],
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                  ),
                  borderRadius: BorderRadius.circular(22),
                  boxShadow: [
                    BoxShadow(
                      color: const Color(0xFF1A6BFF).withOpacity(0.28),
                      blurRadius: 18,
                      offset: const Offset(0, 8),
                    ),
                  ],
                ),
                padding: const EdgeInsets.all(10),
                child: CustomPaint(painter: _NabihLogoPainter()),
              ),
              SegmentedButton<String>(
                showSelectedIcon: false,
                segments: const [
                  ButtonSegment(value: 'ar', label: Text('العربية')),
                  ButtonSegment(value: 'en', label: Text('EN')),
                ],
                selected: {langManager.languageCode},
                onSelectionChanged: (v) => langManager.setLanguage(v.first),
              ),
            ],
          ),
          const SizedBox(height: 32),
          Text(
            strings.welcomeTitle,
            style: theme.textTheme.displaySmall?.copyWith(
              fontWeight: FontWeight.bold,
              height: 1.2,
            ),
          ),
          const SizedBox(height: 12),
          Text(
            strings.welcomeDesc,
            style: theme.textTheme.bodyLarge?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
              height: 1.5,
            ),
          ),
          const SizedBox(height: 32),
          _featureTile(
            theme,
            Icons.account_balance_wallet_outlined,
            Colors.teal,
            strings.featureBudget,
          ),
          const SizedBox(height: 12),
          _featureTile(
            theme,
            Icons.credit_score_outlined,
            Colors.indigo,
            strings.featureDebts,
          ),
          const SizedBox(height: 12),
          _featureTile(
            theme,
            Icons.picture_as_pdf_outlined,
            Colors.red,
            strings.featurePdf,
          ),
        ],
      ),
    );
  }

  Widget _featureTile(
    ThemeData theme,
    IconData icon,
    Color color,
    String title,
  ) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: theme.colorScheme.secondaryContainer.withOpacity(0.45),
        borderRadius: BorderRadius.circular(18),
      ),
      child: Row(
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: color.withOpacity(0.14),
              borderRadius: BorderRadius.circular(13),
            ),
            child: Icon(icon, color: color, size: 22),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Text(
              title,
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _NabihLogoPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width / 100.0;
    final paint = Paint()
      ..color = Colors.white
      ..style = PaintingStyle.stroke
      ..strokeWidth = 7.4 * s
      ..strokeCap = StrokeCap.butt
      ..strokeJoin = StrokeJoin.round;

    canvas.drawCircle(Offset(50 * s, 50 * s), 36 * s, paint);

    final path = Path()
      ..moveTo(34.5 * s, 82.5 * s)
      ..lineTo(34.5 * s, 38.5 * s)
      ..arcToPoint(
        Offset(43.21 * s, 36.44 * s),
        radius: Radius.circular(4.6 * s),
        clockwise: true,
      )
      ..lineTo(56.79 * s, 63.56 * s)
      ..arcToPoint(
        Offset(65.5 * s, 61.5 * s),
        radius: Radius.circular(4.6 * s),
        clockwise: false,
      )
      ..lineTo(65.5 * s, 17.5 * s);

    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _CurrencyPage extends StatelessWidget {
  final _OnboardingStrings strings;
  final String selectedCurrency;
  final Function(String code, String symbol) onCurrencySelected;

  const _CurrencyPage({
    required this.strings,
    required this.selectedCurrency,
    required this.onCurrencySelected,
  });

  static const List<Map<String, String>> _currencies = [
    {'symbol': 'ج.م', 'ar': 'جنيه مصري', 'en': 'Egyptian Pound', 'code': 'EGP'},
    {'symbol': 'ر.س', 'ar': 'ريال سعودي', 'en': 'Saudi Riyal', 'code': 'SAR'},
    {'symbol': 'د.إ', 'ar': 'درهم إماراتي', 'en': 'UAE Dirham', 'code': 'AED'},
    {'symbol': '\$', 'ar': 'دولار أمريكي', 'en': 'US Dollar', 'code': 'USD'},
    {'symbol': '€', 'ar': 'يورو', 'en': 'Euro', 'code': 'EUR'},
    {'symbol': '£', 'ar': 'جنيه إسترليني', 'en': 'British Pound', 'code': 'GBP'},
  ];

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Padding(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            strings.selectCurrency,
            style: theme.textTheme.headlineMedium?.copyWith(
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            strings.chooseCurrencyDesc,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 20),
          Expanded(
            child: ListView.builder(
              itemCount: _currencies.length,
              itemBuilder: (context, index) {
                final item = _currencies[index];
                final isSelected = selectedCurrency == item['code'];
                final displaySym = AppStrings.localizedCurrencySymbol(
                  context,
                  item['code']!,
                  item['symbol']!,
                );

                return Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Material(
                    color: isSelected
                        ? theme.colorScheme.secondaryContainer
                        : theme.colorScheme.surfaceContainerHighest.withOpacity(
                            0.45,
                          ),
                    borderRadius: BorderRadius.circular(18),
                    clipBehavior: Clip.antiAlias,
                    child: InkWell(
                      onTap: () =>
                          onCurrencySelected(item['code']!, item['symbol']!),
                      child: Padding(
                        padding: const EdgeInsets.all(14),
                        child: Row(
                          children: [
                            Container(
                              width: 46,
                              height: 46,
                              decoration: BoxDecoration(
                                color: isSelected
                                    ? theme.colorScheme.onSecondaryContainer
                                          .withOpacity(0.1)
                                    : theme.colorScheme.surface,
                                borderRadius: BorderRadius.circular(13),
                              ),
                              child: Center(
                                child: Text(
                                  displaySym,
                                  style: TextStyle(
                                    color: isSelected
                                        ? theme.colorScheme.onSecondaryContainer
                                        : theme.colorScheme.onSurfaceVariant,
                                    fontWeight: FontWeight.bold,
                                    fontSize: 15,
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 14),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    strings.isAr ? item['ar']! : item['en']!,
                                    style: theme.textTheme.bodyLarge?.copyWith(
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                  Text(
                                    item['code']!,
                                    style: theme.textTheme.bodySmall?.copyWith(
                                      color: theme.colorScheme.onSurfaceVariant,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            if (isSelected)
                              Icon(
                                Icons.check_circle,
                                color: theme.colorScheme.primary,
                              ),
                          ],
                        ),
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _AccountsPage extends StatefulWidget {
  final _OnboardingStrings strings;
  final List<Account> accounts;
  final String selectedCurrency;
  final String selectedSymbol;
  final Function(List<Account>) onAccountsChanged;

  const _AccountsPage({
    required this.strings,
    required this.accounts,
    required this.selectedCurrency,
    required this.selectedSymbol,
    required this.onAccountsChanged,
  });

  @override
  State<_AccountsPage> createState() => _AccountsPageState();
}

class _AccountsPageState extends State<_AccountsPage> {
  late List<Account> _localAccounts;

  @override
  void initState() {
    super.initState();
    _localAccounts = List.from(widget.accounts);
  }

  void _openAddEditSheet({Account? account, int? index}) {
    final displaySym = AppStrings.localizedCurrencySymbol(
      context,
      widget.selectedCurrency,
      widget.selectedSymbol,
    );
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _AddEditAccountSheet(
        strings: widget.strings,
        selectedSymbol: displaySym,
        account: account,
        onSave: (saved) {
          setState(() {
            if (index != null) {
              _localAccounts[index] = saved;
            } else {
              _localAccounts.add(saved);
            }
          });
          widget.onAccountsChanged(_localAccounts);
        },
      ),
    );
  }

  void _confirmDelete(int index) {
    final theme = Theme.of(context);
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(AppStrings.deleteAccount),
        content: Text(
          AppStrings.format(AppStrings.deleteAccountNameConfirm, [
            _localAccounts[index].name,
          ]),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(AppStrings.cancel),
          ),
          FilledButton(
            onPressed: () {
              setState(() => _localAccounts.removeAt(index));
              widget.onAccountsChanged(_localAccounts);
              Navigator.pop(ctx);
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

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Padding(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            widget.strings.addAccounts,
            style: theme.textTheme.headlineMedium?.copyWith(
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            widget.strings.accountsDesc,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 20),
          Expanded(
            child: _localAccounts.isEmpty
                ? Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Container(
                          width: 72,
                          height: 72,
                          decoration: BoxDecoration(
                            color: theme.colorScheme.secondaryContainer
                                .withOpacity(0.5),
                            borderRadius: BorderRadius.circular(22),
                          ),
                          child: Icon(
                            Icons.account_balance_wallet_outlined,
                            size: 34,
                            color: theme.colorScheme.onSecondaryContainer,
                          ),
                        ),
                        const SizedBox(height: 16),
                        Text(
                          AppStrings.noAccountsYet,
                          style: theme.textTheme.titleMedium?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          widget.strings.addAtLeastOne,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  )
                : ListView.builder(
                    itemCount: _localAccounts.length,
                    itemBuilder: (_, index) {
                      final account = _localAccounts[index];
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: Material(
                          color: theme.colorScheme.secondaryContainer
                              .withOpacity(0.5),
                          borderRadius: BorderRadius.circular(18),
                          clipBehavior: Clip.antiAlias,
                          child: InkWell(
                            onTap: () => _openAddEditSheet(
                              account: account,
                              index: index,
                            ),
                            child: Padding(
                              padding: const EdgeInsets.all(14),
                              child: Row(
                                children: [
                                  Container(
                                    width: 44,
                                    height: 44,
                                    decoration: BoxDecoration(
                                      color: account.color.withOpacity(0.15),
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                    child: Icon(
                                      account.icon,
                                      color: account.color,
                                      size: 20,
                                    ),
                                  ),
                                  const SizedBox(width: 14),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          account.name,
                                          style: theme.textTheme.titleMedium
                                              ?.copyWith(
                                                fontWeight: FontWeight.bold,
                                              ),
                                        ),
                                        Text(
                                          widget.strings.accountTypeLabel(
                                            account.type,
                                          ),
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
                                    AppStrings.formatCurrency(
                                      context,
                                      account.initialBalance,
                                      widget.selectedCurrency,
                                      widget.selectedSymbol,
                                    ),
                                    style: theme.textTheme.titleSmall?.copyWith(
                                      fontWeight: FontWeight.bold,
                                      color: theme.colorScheme.primary,
                                    ),
                                  ),
                                  IconButton(
                                    icon: Icon(
                                      Icons.delete_outline,
                                      color: theme.colorScheme.error,
                                    ),
                                    onPressed: () => _confirmDelete(index),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      );
                    },
                  ),
          ),
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            child: FilledButton.tonalIcon(
              onPressed: () => _openAddEditSheet(),
              icon: const Icon(Icons.add),
              label: Text(AppStrings.addAccount),
              style: FilledButton.styleFrom(
                padding: const EdgeInsets.symmetric(vertical: 16),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _AddEditAccountSheet extends StatefulWidget {
  final _OnboardingStrings strings;
  final String selectedSymbol;
  final Account? account;
  final Function(Account) onSave;

  const _AddEditAccountSheet({
    required this.strings,
    required this.selectedSymbol,
    this.account,
    required this.onSave,
  });

  @override
  State<_AddEditAccountSheet> createState() => _AddEditAccountSheetState();
}

class _AddEditAccountSheetState extends State<_AddEditAccountSheet> {
  late TextEditingController _nameController;
  late TextEditingController _balanceController;
  late AccountType _selectedType;
  late IconData _selectedIcon;
  late Color _selectedColor;

  static const _typeIcons = {
    AccountType.wallet: Icons.account_balance_wallet,
    AccountType.bank: Icons.account_balance,
    AccountType.card: Icons.credit_card,
    AccountType.savings: Icons.savings,
    AccountType.investment: Icons.trending_up,
  };

  static const _colors = [
    Colors.teal,
    Colors.blue,
    Colors.purple,
    Colors.orange,
    Colors.green,
    Colors.pink,
    Colors.red,
    Colors.indigo,
  ];

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController(text: widget.account?.name ?? '');
    _selectedType = widget.account?.type ?? AccountType.wallet;
    _selectedIcon = widget.account?.icon ?? Icons.account_balance_wallet;
    _selectedColor = widget.account?.color ?? Colors.teal;
    final isSavings = _selectedType == AccountType.savings;
    _balanceController = TextEditingController(
      text: isSavings
          ? ''
          : (widget.account != null
                ? NumberFormat(
                    '#,##0',
                    'en_US',
                  ).format(widget.account!.initialBalance)
                : ''),
    );
  }

  @override
  void dispose() {
    _nameController.dispose();
    _balanceController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isEditing = widget.account != null;
    final isSavings = _selectedType == AccountType.savings;

    return Container(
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
              isEditing ? AppStrings.editAccount : AppStrings.addAccount,
              style: theme.textTheme.headlineSmall?.copyWith(
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 20),
            TextField(
              controller: _nameController,
              autofocus: true,
              decoration: InputDecoration(
                labelText: AppStrings.accountName,
                hintText: AppStrings.accountNameHint,
                filled: true,
                fillColor: theme.colorScheme.surfaceContainerHighest,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: BorderSide.none,
                ),
                prefixIcon: const Icon(Icons.label_outline),
              ),
            ),
            const SizedBox(height: 16),
            if (!isSavings)
              Material(
                color: theme.colorScheme.secondaryContainer,
                borderRadius: BorderRadius.circular(20),
                child: Padding(
                  padding: const EdgeInsets.all(18),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        AppStrings.initialBalance,
                        style: theme.textTheme.labelLarge?.copyWith(
                          color: theme.colorScheme.onSecondaryContainer,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 6),
                      TextField(
                        controller: _balanceController,
                        keyboardType: TextInputType.number,
                        style: theme.textTheme.displaySmall?.copyWith(
                          fontWeight: FontWeight.bold,
                        ),
                        decoration: InputDecoration(
                          border: InputBorder.none,
                          hintText: '0',
                          prefixText: '${widget.selectedSymbol} ',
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
              )
            else
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: theme.colorScheme.secondaryContainer.withOpacity(0.5),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Row(
                  children: [
                    Icon(Icons.info_outline, color: theme.colorScheme.primary),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        AppStrings.savingsAccountInfo,
                        style: theme.textTheme.bodySmall,
                      ),
                    ),
                  ],
                ),
              ),
            const SizedBox(height: 20),
            Text(
              AppStrings.accountType,
              style: theme.textTheme.titleSmall?.copyWith(
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: AccountType.values.map((type) {
                return FilterChip(
                  label: Text(widget.strings.accountTypeLabel(type)),
                  selected: _selectedType == type,
                  onSelected: (selected) {
                    if (selected) {
                      setState(() {
                        _selectedType = type;
                        _selectedIcon = _typeIcons[type]!;
                        if (type == AccountType.savings) {
                          _balanceController.clear();
                        }
                      });
                    }
                  },
                );
              }).toList(),
            ),
            const SizedBox(height: 20),
            Text(
              AppStrings.color,
              style: theme.textTheme.titleSmall?.copyWith(
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 12,
              runSpacing: 12,
              children: _colors.map((color) {
                final isSelected = _selectedColor == color;
                return InkWell(
                  onTap: () => setState(() => _selectedColor = color),
                  borderRadius: BorderRadius.circular(24),
                  child: Container(
                    width: 42,
                    height: 42,
                    decoration: BoxDecoration(
                      color: color,
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: isSelected
                            ? theme.colorScheme.onSurface
                            : Colors.transparent,
                        width: 3,
                      ),
                    ),
                    child: isSelected
                        ? const Icon(Icons.check, color: Colors.white, size: 20)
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
                      final name = _nameController.text.trim();
                      if (name.isEmpty) return;
                      final clean = ThousandsSeparatorInputFormatter
                          .normalizeDigits(_balanceController.text);
                      final initialBalance = isSavings
                          ? 0.0
                          : (double.tryParse(clean) ?? 0.0);

                      widget.onSave(
                        Account(
                          id:
                              widget.account?.id ??
                              DateTime.now().millisecondsSinceEpoch.toString(),
                          name: name,
                          type: _selectedType,
                          initialBalance: initialBalance,
                          icon: _selectedIcon,
                          color: _selectedColor,
                        ),
                      );
                      Navigator.pop(context);
                    },
                    style: FilledButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 16),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    child: Text(
                      isEditing ? AppStrings.update : AppStrings.addAccount,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _DatePage extends StatelessWidget {
  final _OnboardingStrings strings;
  final DateTime? selectedDate;
  final Function(DateTime) onDateSelected;

  const _DatePage({
    required this.strings,
    required this.selectedDate,
    required this.onDateSelected,
  });

  DateTime _endOfCurrentMonth() {
    final now = DateTime.now();
    final lastDay = DateTime(now.year, now.month + 1, 0);
    return lastDay.isAfter(now) ? lastDay : DateTime(now.year, now.month + 2, 0);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final daysRemaining = selectedDate == null
        ? 0
        : DateTime(
            selectedDate!.year,
            selectedDate!.month,
            selectedDate!.day,
          ).difference(today).inDays.clamp(1, 3650);

    return Padding(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            strings.budgetPeriod,
            style: theme.textTheme.headlineMedium?.copyWith(
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            strings.budgetPeriodDesc,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 24),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              ActionChip(
                label: Text(strings.days7),
                onPressed: () =>
                    onDateSelected(today.add(const Duration(days: 7))),
              ),
              ActionChip(
                label: Text(strings.days15),
                onPressed: () =>
                    onDateSelected(today.add(const Duration(days: 15))),
              ),
              ActionChip(
                label: Text(strings.days30),
                onPressed: () =>
                    onDateSelected(today.add(const Duration(days: 30))),
              ),
              ActionChip(
                label: Text(strings.endOfMonth),
                onPressed: () => onDateSelected(_endOfCurrentMonth()),
              ),
            ],
          ),
          const Spacer(),
          Center(
            child: Column(
              children: [
                Material(
                  color: theme.colorScheme.secondaryContainer,
                  borderRadius: BorderRadius.circular(22),
                  clipBehavior: Clip.antiAlias,
                  child: InkWell(
                    onTap: () async {
                      final date = await showDatePicker(
                        context: context,
                        initialDate:
                            selectedDate ?? today.add(const Duration(days: 30)),
                        firstDate: today.add(const Duration(days: 1)),
                        lastDate: today.add(const Duration(days: 3650)),
                      );
                      if (date != null) onDateSelected(date);
                    },
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 28,
                        vertical: 20,
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.calendar_today_rounded,
                            color: theme.colorScheme.onSecondaryContainer,
                            size: 26,
                          ),
                          const SizedBox(width: 16),
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                strings.endDate,
                                style: theme.textTheme.labelMedium?.copyWith(
                                  color: theme.colorScheme.onSecondaryContainer
                                      .withOpacity(0.75),
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                selectedDate == null
                                    ? strings.selectDate
                                    : strings.formatDate(selectedDate!),
                                style: theme.textTheme.titleLarge?.copyWith(
                                  fontWeight: FontWeight.bold,
                                  color: theme.colorScheme.onSecondaryContainer,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                if (selectedDate != null) ...[
                  const SizedBox(height: 16),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 18,
                      vertical: 10,
                    ),
                    decoration: BoxDecoration(
                      color: theme.colorScheme.primaryContainer,
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.schedule,
                          size: 18,
                          color: theme.colorScheme.onPrimaryContainer,
                        ),
                        const SizedBox(width: 8),
                        Text(
                          strings.daysFromNow(daysRemaining),
                          style: theme.textTheme.titleSmall?.copyWith(
                            color: theme.colorScheme.onPrimaryContainer,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),
          const Spacer(),
        ],
      ),
    );
  }
}
