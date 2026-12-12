import 'dart:convert';
import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart' hide Category;
import 'package:flutter/material.dart';
import 'package:local_auth/local_auth.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:wallet/constants/app_strings.dart';
import 'package:wallet/helper/icon.dart';
import 'package:wallet/home.dart';
import 'package:wallet/model.dart';
import 'package:wallet/onboarding.dart';
import 'package:wallet/widgets/home_widget_helper.dart';

class AppController extends StatefulWidget {
  const AppController({super.key});

  @override
  State<AppController> createState() => _AppControllerState();
}

class _AppControllerState extends State<AppController> {
  bool _isOnboarded = false;
  String _currency = 'EGP';
  String _currencySymbol = 'ج.م';
  double _totalBudget = 0;
  DateTime _finalDate = DateTime.now().add(const Duration(days: 30));
  List<Transaction> _transactions = [];
  List<Account> _accounts = [];
  List<Category> _categories = [];
  List<Debt> _debts = [];
  List<DebtTransaction> _debtTransactions = [];

  bool _isLoading = true;
  bool _biometricEnabled = false;
  bool _isAuthenticated = false;
  bool _isPinFallback = false;
  String? _hashedPin;
  final LocalAuthentication _localAuth = LocalAuthentication();
  DateTime? _debugCurrentDate;

  void _handleDebugDateChange(DateTime newDate) {
    setState(() {
      _debugCurrentDate = newDate;
    });
  }

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  Account _defaultAccount() => Account(
    id: 'default_wallet',
    name: 'Wallet',
    type: AccountType.wallet,
    initialBalance: 0,
    icon: Icons.account_balance_wallet,
    color: Colors.teal,
  );

  double _computeTotalBudget(List<Account> accounts) {
    return accounts
        .where((a) => a.type != AccountType.savings)
        .fold(0.0, (sum, a) => sum + a.initialBalance);
  }

  Future<void> _loadData() async {
    final prefs = await SharedPreferences.getInstance();

    final isOnboarded = prefs.getBool('isOnboarded') ?? false;
    final savedCurrency = prefs.getString('currency') ?? 'EGP';
    final savedSymbol = prefs.getString('currencySymbol') ?? 'ج.م';
    final biometricEnabled = prefs.getBool('biometric_enabled') ?? false;
    final hashedPin = prefs.getString('auth_pin_hash');

    final dateString = prefs.getString('finalDate');
    final finalDate = dateString != null
        ? DateTime.parse(dateString)
        : DateTime.now().add(const Duration(days: 30));

    List<Transaction> transactions = [];
    final transactionsJson = prefs.getString('transactions');
    if (transactionsJson != null) {
      final List<dynamic> decoded = json.decode(transactionsJson);
      transactions = decoded.map((e) => Transaction.fromJson(e)).toList();
    }

    List<Account> accounts = [];
    final accountsJson = prefs.getString('accounts');
    if (accountsJson != null) {
      final List<dynamic> decoded = json.decode(accountsJson);
      accounts = decoded.map((e) => Account.fromJson(e)).toList();
    }
    if (isOnboarded && accounts.isEmpty) {
      accounts = [_defaultAccount()];
    }

    final savedBudget = accounts.isNotEmpty
        ? _computeTotalBudget(accounts)
        : (prefs.getDouble('totalBudget') ?? 0);

    List<Category> categories;
    final categoriesJson = prefs.getString('categories');
    if (categoriesJson != null) {
      final List<dynamic> decoded = json.decode(categoriesJson);
      categories = decoded.map((e) => Category.fromJson(e)).toList();
      if (!categories.any((c) => c.name == 'Transfer')) {
        categories.add(
          Category(
            id: '10',
            name: 'Transfer',
            icon: Icons.swap_horiz,
            color: Colors.blueGrey,
            isExpense: true,
            isDeletable: false,
          ),
        );
      }
    } else {
      categories = _getDefaultCategories();
    }

    List<Debt> debts = [];
    final debtsJson = prefs.getString('debts');
    if (debtsJson != null) {
      final List<dynamic> decoded = json.decode(debtsJson);
      debts = decoded.map((e) => Debt.fromJson(e)).toList();
    }

    List<DebtTransaction> debtTransactions = [];
    final debtTxJson = prefs.getString('debtTransactions');
    if (debtTxJson != null) {
      final List<dynamic> decoded = json.decode(debtTxJson);
      debtTransactions = decoded
          .map((e) => DebtTransaction.fromJson(e))
          .toList();
    }

    setState(() {
      _isOnboarded = isOnboarded;
      _currency = savedCurrency;
      _currencySymbol = savedSymbol;
      _totalBudget = savedBudget;
      _finalDate = finalDate;
      _transactions = transactions;
      _accounts = accounts;
      _categories = categories;
      _debts = debts;
      _debtTransactions = debtTransactions;
      _biometricEnabled = biometricEnabled;
      _hashedPin = hashedPin;
      _isLoading = false;
    });

    if (_biometricEnabled && _isOnboarded) {
      _authenticateUser();
    } else {
      setState(() => _isAuthenticated = true);
    }
  }

  void _completeOnboarding(
    String currency,
    String symbol,
    double budget,
    DateTime finalDate,
    List<Account> accounts,
  ) {
    final finalAccounts = accounts.isNotEmpty ? accounts : [_defaultAccount()];
    setState(() {
      _isOnboarded = true;
      _currency = currency;
      _currencySymbol = symbol;
      _accounts = finalAccounts;
      _totalBudget = _computeTotalBudget(finalAccounts);
      _finalDate = finalDate;
      _isAuthenticated = true;
    });
    _saveData();
  }

  String _hashPin(String pin) {
    final bytes = utf8.encode(pin);
    final digest = sha256.convert(bytes);
    return digest.toString();
  }

  Future<void> _verifyPin(String pin) async {
    if (_hashedPin == null) {
      final prefs = await SharedPreferences.getInstance();
      final hash = _hashPin(pin);
      await prefs.setString('auth_pin_hash', hash);
      setState(() {
        _hashedPin = hash;
        _isAuthenticated = true;
        _isPinFallback = false;
      });
    } else {
      if (_hashPin(pin) == _hashedPin) {
        setState(() {
          _isAuthenticated = true;
          _isPinFallback = false;
        });
      } else {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(AppStrings.incorrectPin),
              backgroundColor: Colors.red,
            ),
          );
        }
      }
    }
  }

  Future<void> _authenticateUser() async {
    if (kIsWeb || !_biometricEnabled) {
      setState(() => _isAuthenticated = true);
      return;
    }

    try {
      final canAuth = await _localAuth.canCheckBiometrics;
      final isDeviceSupported = await _localAuth.isDeviceSupported();

      if (!canAuth || !isDeviceSupported) {
        setState(() => _isPinFallback = true);
        return;
      }

      final authenticated = await _localAuth.authenticate(
        localizedReason: AppStrings.authenticateToAccess,
        options: const AuthenticationOptions(
          stickyAuth: true,
          biometricOnly: false,
        ),
      );

      if (authenticated) {
        setState(() => _isAuthenticated = true);
      } else {
        _showAuthenticationFailedDialog();
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              AppStrings.format(AppStrings.authenticationFailed, [
                e.toString(),
              ]),
            ),
            backgroundColor: Colors.orange,
          ),
        );
      }
      setState(() => _isPinFallback = true);
    }
  }

  void _showAuthenticationFailedDialog() {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => AlertDialog(
        icon: const Icon(Icons.lock_outline, color: Colors.red, size: 48),
        title: Text(AppStrings.authenticationFailedTitle),
        content: Text(AppStrings.biometricFailedMessage),
        actions: [
          TextButton(
            onPressed: () {
              Navigator.pop(context);
              setState(() => _isPinFallback = true);
            },
            child: Text(AppStrings.usePin),
          ),
          FilledButton(
            onPressed: () {
              Navigator.pop(context);
              _authenticateUser();
            },
            child: Text(AppStrings.retry),
          ),
        ],
      ),
    );
  }

  List<Category> _getDefaultCategories() {
    return [
      Category(
        id: '1',
        name: 'Food',
        icon: Icons.restaurant,
        color: Colors.orange,
        isExpense: true,
      ),
      Category(
        id: '2',
        name: 'Transport',
        icon: Icons.directions_car,
        color: Colors.blue,
        isExpense: true,
      ),
      Category(
        id: '3',
        name: 'Shopping',
        icon: Icons.shopping_bag,
        color: Colors.purple,
        isExpense: true,
      ),
      Category(
        id: '4',
        name: 'Entertainment',
        icon: Icons.movie,
        color: Colors.pink,
        isExpense: true,
      ),
      Category(
        id: '5',
        name: 'Bills',
        icon: Icons.receipt_long,
        color: Colors.red,
        isExpense: true,
      ),
      Category(
        id: '6',
        name: 'Health',
        icon: Icons.medical_services,
        color: Colors.green,
        isExpense: true,
      ),
      Category(
        id: '7',
        name: 'Salary',
        icon: Icons.payments,
        color: Colors.teal,
        isExpense: false,
      ),
      Category(
        id: '8',
        name: 'Business',
        icon: Icons.business,
        color: Colors.indigo,
        isExpense: false,
      ),
      Category(
        id: '9',
        name: 'Gifts',
        icon: Icons.card_giftcard,
        color: Colors.amber,
        isExpense: false,
      ),
      Category(
        id: '10',
        name: 'Transfer',
        icon: Icons.swap_horiz,
        color: Colors.blueGrey,
        isExpense: true,
        isDeletable: false,
      ),
      Category(
        id: '11',
        name: 'Other',
        icon: Icons.more_horiz,
        color: Colors.grey,
        isExpense: false,
      ),
    ];
  }

  Future<void> _saveData() async {
    final prefs = await SharedPreferences.getInstance();

    await prefs.setBool('isOnboarded', _isOnboarded);
    await prefs.setString('currency', _currency);
    await prefs.setString('currencySymbol', _currencySymbol);
    await prefs.setDouble('totalBudget', _totalBudget);
    await prefs.setString('finalDate', _finalDate.toIso8601String());

    if (_hashedPin != null) {
      await prefs.setString('auth_pin_hash', _hashedPin!);
    }

    if (_isOnboarded && _accounts.isNotEmpty) {
      final currentBalance =
          _totalBudget +
          _transactions.fold<double>(0.0, (sum, t) {
            final account = _accounts.firstWhere(
              (a) => a.id == t.accountId,
              orElse: () => _accounts.first,
            );
            if (account.type == AccountType.savings && !t.isIncome) return sum;
            return sum + (t.isIncome ? t.amount : -t.amount);
          });

      await HomeWidgetHelper.updateBalance(
        balance: currentBalance,
        currencySymbol: _currencySymbol,
      );
    }

    await prefs.setString(
      'transactions',
      json.encode(_transactions.map((e) => e.toJson()).toList()),
    );
    await prefs.setString(
      'accounts',
      json.encode(_accounts.map((e) => e.toJson()).toList()),
    );
    await prefs.setString(
      'categories',
      json.encode(_categories.map((e) => e.toJson()).toList()),
    );
    await prefs.setString(
      'debts',
      json.encode(_debts.map((e) => e.toJson()).toList()),
    );
    await prefs.setString(
      'debtTransactions',
      json.encode(_debtTransactions.map((e) => e.toJson()).toList()),
    );
  }

  Future<void> _saveBiometricPreference(bool value) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('biometric_enabled', value);
    setState(() {
      _biometricEnabled = value;
      if (!value) {
        _hashedPin = null;
        prefs.remove('auth_pin_hash');
      }
    });
  }

  void _addTransaction(Transaction transaction) {
    setState(() => _transactions.add(transaction));
    _saveData();
  }

  void _addAccount(Account account) {
    setState(() {
      _accounts.add(account);
      _totalBudget = _computeTotalBudget(_accounts);
    });
    _saveData();
  }

  void _updateAccount(Account updatedAccount) {
    setState(() {
      final index = _accounts.indexWhere((a) => a.id == updatedAccount.id);
      if (index != -1) {
        _accounts[index] = updatedAccount;
        _totalBudget = _computeTotalBudget(_accounts);
      }
    });
    _saveData();
  }

  void _deleteAccount(String accountId) {
    setState(() {
      _accounts.removeWhere((a) => a.id == accountId);
      _transactions.removeWhere((t) => t.accountId == accountId);
      if (_accounts.isEmpty) {
        _accounts.add(_defaultAccount());
      }
      _totalBudget = _computeTotalBudget(_accounts);
    });
    _saveData();
  }

  void _deleteTransaction(String transactionId) {
    setState(() => _transactions.removeWhere((t) => t.id == transactionId));
    _saveData();
  }

  void _updateTransaction(Transaction updatedTransaction) {
    setState(() {
      final index = _transactions.indexWhere(
        (t) => t.id == updatedTransaction.id,
      );
      if (index != -1) _transactions[index] = updatedTransaction;
    });
    _saveData();
  }

  void _addCategory(Category category) {
    setState(() => _categories.add(category));
    _saveData();
  }

  void _updateCategory(Category updatedCategory) {
    setState(() {
      final index = _categories.indexWhere((c) => c.id == updatedCategory.id);
      if (index != -1) _categories[index] = updatedCategory;
    });
    _saveData();
  }

  void _deleteCategory(String categoryId) {
    setState(() => _categories.removeWhere((c) => c.id == categoryId));
    _saveData();
  }

  void _updateFinalDate(DateTime newDate) {
    setState(() => _finalDate = newDate);
    _saveData();
  }

  void _reorderAccounts(int oldIndex, int newIndex) {
    setState(() {
      final item = _accounts.removeAt(oldIndex);
      _accounts.insert(newIndex, item);
    });
    _saveData();
  }

  void _addDebt(Debt debt) {
    setState(() => _debts.add(debt));
    _saveData();
  }

  void _deleteDebt(String debtId) {
    setState(() {
      _debts.removeWhere((d) => d.id == debtId);
      _debtTransactions.removeWhere((t) => t.debtId == debtId);
    });
    _saveData();
  }

  void _reorderDebts(int oldIndex, int newIndex) {
    setState(() {
      final item = _debts.removeAt(oldIndex);
      _debts.insert(newIndex, item);
    });
    _saveData();
  }

  void _addDebtTransaction(DebtTransaction debtTx, {String? debtName}) {
    setState(() {
      _debtTransactions.add(debtTx);

      if (debtTx.isPayment &&
          debtTx.accountId != null &&
          _accounts.any((a) => a.id == debtTx.accountId)) {
        final expenseCategory = _categories.firstWhere(
          (c) => c.isExpense && c.name != 'Transfer',
          orElse: () => _categories.first,
        );
        final notePrefix = debtName != null
            ? AppStrings.format(AppStrings.debtPaymentNote, [debtName])
            : AppStrings.recordPayment;
        final fullNote = debtTx.note.isNotEmpty
            ? '$notePrefix - ${debtTx.note}'
            : notePrefix;

        _transactions.add(
          Transaction(
            id: 'debt_${debtTx.id}',
            amount: debtTx.amount,
            isIncome: false,
            date: debtTx.date,
            accountId: debtTx.accountId!,
            categoryId: expenseCategory.id,
            note: fullNote,
          ),
        );
      }
    });
    _saveData();
  }

  void _deleteDebtTransaction(String debtTransactionId) {
    setState(() {
      _debtTransactions.removeWhere((t) => t.id == debtTransactionId);
      _transactions.removeWhere((t) => t.id == 'debt_$debtTransactionId');
    });
    _saveData();
  }

  Future<void> _resetApp() async {
    final prefs = await SharedPreferences.getInstance();
    final savedLang = prefs.getString('language_code');
    final savedTheme = prefs.getInt('theme_mode');
    final savedDynamic = prefs.getBool('use_dynamic_color');

    await prefs.clear();
    if (savedLang != null) await prefs.setString('language_code', savedLang);
    if (savedTheme != null) await prefs.setInt('theme_mode', savedTheme);
    if (savedDynamic != null) {
      await prefs.setBool('use_dynamic_color', savedDynamic);
    }

    setState(() {
      _isOnboarded = false;
      _currency = 'EGP';
      _currencySymbol = 'ج.م';
      _totalBudget = 0;
      _finalDate = DateTime.now().add(const Duration(days: 30));
      _transactions = [];
      _accounts = [];
      _categories = _getDefaultCategories();
      _debts = [];
      _debtTransactions = [];
      _biometricEnabled = false;
      _hashedPin = null;
      _isPinFallback = false;
      _isAuthenticated = true;
    });
  }

  Future<String> _exportData() async {
    final data = {
      'app': 'Nabih Wallet',
      'version': '1.0',
      'exportDate': DateTime.now().toIso8601String(),
      'currency': _currency,
      'currencySymbol': _currencySymbol,
      'totalBudget': _totalBudget,
      'finalDate': _finalDate.toIso8601String(),
      'biometricEnabled': _biometricEnabled,
      'transactions': _transactions.map((e) => e.toJson()).toList(),
      'accounts': _accounts.map((e) => e.toJson()).toList(),
      'categories': _categories.map((e) => e.toJson()).toList(),
      'debts': _debts.map((e) => e.toJson()).toList(),
      'debtTransactions': _debtTransactions.map((e) => e.toJson()).toList(),
    };
    return json.encode(data);
  }

  Color _colorFromKey(String? key) {
    switch (key?.toLowerCase()) {
      case 'amber':
        return Colors.amber;
      case 'orange':
        return Colors.orange;
      case 'teal':
        return Colors.teal;
      case 'indigo':
        return Colors.indigo;
      case 'brown':
        return Colors.brown;
      case 'blue':
        return Colors.blue;
      case 'purple':
        return Colors.purple;
      case 'emerald':
      case 'green':
        return Colors.green;
      case 'pink':
        return Colors.pink;
      case 'violet':
        return Colors.deepPurple;
      case 'cyan':
        return Colors.cyan;
      case 'rose':
      case 'red':
        return Colors.red;
      case 'lime':
        return Colors.lime;
      case 'slate':
        return Colors.blueGrey;
      case 'gray':
      case 'grey':
      default:
        return Colors.grey;
    }
  }

  Future<void> _importData(String jsonString) async {
    try {
      final data = json.decode(jsonString) as Map<String, dynamic>;

      if (data['schemaVersion'] != null) {
        final defaultAcc = _accounts.isNotEmpty
            ? _accounts.first
            : _defaultAccount();

        final importedCategories = <Category>[];
        if (data['categories'] is List) {
          for (final item in data['categories'] as List) {
            final map = item as Map<String, dynamic>;
            importedCategories.add(
              Category(
                id: map['id'].toString(),
                name: map['name']?.toString() ?? '',
                icon: IconHelper.getIcon(
                  map['iconKey']?.toString() ?? 'category',
                ),
                color: _colorFromKey(map['colorKey']?.toString()),
                isExpense:
                    (map['type']?.toString().toUpperCase() ?? 'EXPENSE') ==
                    'EXPENSE',
              ),
            );
          }
        }
        if (!importedCategories.any((c) => c.name == 'Transfer')) {
          importedCategories.add(
            Category(
              id: 'transfer_default',
              name: 'Transfer',
              icon: Icons.swap_horiz,
              color: Colors.blueGrey,
              isExpense: true,
              isDeletable: false,
            ),
          );
        }

        final importedTransactions = <Transaction>[];
        if (data['transactions'] is List) {
          for (final item in data['transactions'] as List) {
            final map = item as Map<String, dynamic>;
            final ts = (map['timestamp'] as num?)?.toInt();
            importedTransactions.add(
              Transaction(
                id: map['id'].toString(),
                amount: (map['amount'] as num? ?? 0).toDouble(),
                isIncome:
                    (map['type']?.toString().toUpperCase() ?? 'EXPENSE') ==
                    'INCOME',
                date: ts != null
                    ? DateTime.fromMillisecondsSinceEpoch(ts)
                    : DateTime.now(),
                accountId: defaultAcc.id,
                categoryId: map['categoryId'].toString(),
                note: map['note']?.toString() ?? '',
              ),
            );
          }
        }

        final importedDebts = <Debt>[];
        if (data['debts'] is List) {
          for (final item in data['debts'] as List) {
            final map = item as Map<String, dynamic>;
            importedDebts.add(
              Debt(
                id: map['id'].toString(),
                name: (map['name'] ?? map['personName'] ?? '').toString(),
                type: DebtType.personal,
                initialAmount:
                    ((map['initialAmount'] ?? map['amount'] ?? 0) as num)
                        .toDouble(),
                icon: Icons.payments,
                color: Colors.teal,
              ),
            );
          }
        }

        final importedDebtTx = <DebtTransaction>[];
        if (data['debtPayments'] is List) {
          for (final item in data['debtPayments'] as List) {
            final map = item as Map<String, dynamic>;
            final ts = (map['timestamp'] as num?)?.toInt();
            importedDebtTx.add(
              DebtTransaction(
                id: map['id'].toString(),
                debtId: map['debtId'].toString(),
                amount: (map['amount'] as num? ?? 0).toDouble(),
                isPayment: true,
                date: ts != null
                    ? DateTime.fromMillisecondsSinceEpoch(ts)
                    : DateTime.now(),
                note: map['note']?.toString() ?? '',
              ),
            );
          }
        }

        setState(() {
          _isOnboarded = true;
          _currency = 'EGP';
          _currencySymbol = 'ج.م';
          _accounts = [defaultAcc];
          _totalBudget = _computeTotalBudget(_accounts);
          if (importedCategories.isNotEmpty) _categories = importedCategories;
          _transactions = importedTransactions;
          _debts = importedDebts;
          _debtTransactions = importedDebtTx;
        });

        await _saveData();
        return;
      }

      setState(() {
        _isOnboarded = true;
        _currency = data['currency'] ?? _currency;
        _currencySymbol = data['currencySymbol'] ?? _currencySymbol;
        _biometricEnabled = data['biometricEnabled'] ?? false;

        if (data['finalDate'] != null) {
          _finalDate = DateTime.parse(data['finalDate']);
        }

        if (data['categories'] != null) {
          final List<dynamic> categoriesJson = data['categories'];
          _categories = categoriesJson
              .map((e) => Category.fromJson(e))
              .toList();
          if (!_categories.any((c) => c.name == 'Transfer')) {
            _categories.add(
              Category(
                id: '10',
                name: 'Transfer',
                icon: Icons.swap_horiz,
                color: Colors.blueGrey,
                isExpense: true,
                isDeletable: false,
              ),
            );
          }
        }

        if (data['accounts'] != null) {
          final List<dynamic> accountsJson = data['accounts'];
          _accounts = accountsJson.map((e) => Account.fromJson(e)).toList();
        }
        if (_accounts.isEmpty) {
          _accounts = [_defaultAccount()];
        }
        _totalBudget = _computeTotalBudget(_accounts);

        if (data['transactions'] != null) {
          final List<dynamic> transactionsJson = data['transactions'];
          _transactions = transactionsJson
              .map((e) => Transaction.fromJson(e))
              .toList();
        }

        if (data['debts'] != null) {
          final List<dynamic> debtsJson = data['debts'];
          _debts = debtsJson.map((e) => Debt.fromJson(e)).toList();
        }

        if (data['debtTransactions'] != null) {
          final List<dynamic> debtTxJson = data['debtTransactions'];
          _debtTransactions = debtTxJson
              .map((e) => DebtTransaction.fromJson(e))
              .toList();
        }
      });

      await _saveData();
    } catch (e) {
      throw Exception('Failed to import data: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    AppStrings.init(context);

    if (_isLoading) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    if (!_isOnboarded) {
      return OnboardingFlow(onComplete: _completeOnboarding);
    }

    if (_biometricEnabled && _isPinFallback) {
      return _PinScreen(
        isSettingPin: _hashedPin == null,
        onPinEntered: _verifyPin,
      );
    }

    if (_biometricEnabled && !_isAuthenticated) {
      return Scaffold(
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24.0),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Container(
                  padding: const EdgeInsets.all(24),
                  decoration: BoxDecoration(
                    color: Theme.of(context).colorScheme.primaryContainer,
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    Icons.lock_rounded,
                    size: 64,
                    color: Theme.of(context).colorScheme.onPrimaryContainer,
                  ),
                ),
                const SizedBox(height: 32),
                Text(
                  AppStrings.appName,
                  style: TextStyle(
                    fontSize: 32,
                    fontWeight: FontWeight.bold,
                    color: Theme.of(context).colorScheme.onSurface,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  AppStrings.authenticateToAccess,
                  style: TextStyle(
                    fontSize: 16,
                    color: Theme.of(
                      context,
                    ).colorScheme.onSurface.withOpacity(0.7),
                  ),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 64),
                FilledButton.tonalIcon(
                  onPressed: _authenticateUser,
                  icon: const Icon(Icons.fingerprint),
                  label: Text(AppStrings.authenticate),
                  style: FilledButton.styleFrom(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 32,
                      vertical: 16,
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                TextButton(
                  onPressed: () => setState(() => _isPinFallback = true),
                  child: Text(AppStrings.usePinInstead),
                ),
              ],
            ),
          ),
        ),
      );
    }

    return HomeScreen(
      currency: _currency,
      currencySymbol: _currencySymbol,
      totalBudget: _totalBudget,
      finalDate: _finalDate,
      transactions: _transactions,
      accounts: _accounts,
      categories: _categories,
      debts: _debts,
      debtTransactions: _debtTransactions,
      onAddTransaction: _addTransaction,
      onAddAccount: _addAccount,
      onUpdateAccount: _updateAccount,
      onDeleteTransaction: _deleteTransaction,
      onDeleteAccount: _deleteAccount,
      onUpdateTransaction: _updateTransaction,
      onAddCategory: _addCategory,
      onUpdateCategory: _updateCategory,
      onDeleteCategory: _deleteCategory,
      onAddDebt: _addDebt,
      onDeleteDebt: _deleteDebt,
      onReorderDebts: _reorderDebts,
      onAddDebtTransaction: _addDebtTransaction,
      onDeleteDebtTransaction: _deleteDebtTransaction,
      onUpdateFinalDate: _updateFinalDate,
      onReset: _resetApp,
      onExportData: _exportData,
      onImportData: _importData,
      biometricEnabled: _biometricEnabled,
      onBiometricChanged: _saveBiometricPreference,
      debugCurrentDate: _debugCurrentDate,
      onDebugDateChange: _handleDebugDateChange,
      onReorderAccounts: _reorderAccounts,
    );
  }
}

class _PinScreen extends StatefulWidget {
  final bool isSettingPin;
  final Future<void> Function(String pin) onPinEntered;

  const _PinScreen({required this.isSettingPin, required this.onPinEntered});

  @override
  State<_PinScreen> createState() => _PinScreenState();
}

class _PinScreenState extends State<_PinScreen> {
  final _pinController = TextEditingController();
  final _confirmController = TextEditingController();
  bool _obscurePin = true;
  bool _obscureConfirm = true;
  bool _isLoading = false;

  @override
  void dispose() {
    _pinController.dispose();
    _confirmController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final pin = _pinController.text.trim();

    if (pin.isEmpty) {
      _showError(AppStrings.pleaseEnterPin);
      return;
    }

    if (pin.length < 4) {
      _showError(AppStrings.pinMinLengthError);
      return;
    }

    if (widget.isSettingPin) {
      final confirm = _confirmController.text.trim();
      if (pin != confirm) {
        _showError(AppStrings.pinsDoNotMatch);
        return;
      }
    }

    setState(() => _isLoading = true);
    try {
      await widget.onPinEntered(pin);
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  void _showError(String message) {
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(message),
          backgroundColor: Colors.red,
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    AppStrings.init(context);
    final theme = Theme.of(context);

    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 32),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 400),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Container(
                    alignment: Alignment.center,
                    child: Container(
                      padding: const EdgeInsets.all(24),
                      decoration: BoxDecoration(
                        color: theme.colorScheme.primaryContainer,
                        shape: BoxShape.circle,
                      ),
                      child: Icon(
                        Icons.pin_outlined,
                        size: 48,
                        color: theme.colorScheme.onPrimaryContainer,
                      ),
                    ),
                  ),
                  const SizedBox(height: 24),
                  Text(
                    widget.isSettingPin
                        ? AppStrings.createPin
                        : AppStrings.enterYourPin,
                    textAlign: TextAlign.center,
                    style: theme.textTheme.headlineSmall?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    widget.isSettingPin
                        ? AppStrings.setPinFallbackDesc
                        : AppStrings.usePinToUnlock,
                    textAlign: TextAlign.center,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 40),
                  TextField(
                    controller: _pinController,
                    obscureText: _obscurePin,
                    keyboardType: TextInputType.number,
                    maxLength: 8,
                    autofocus: true,
                    decoration: InputDecoration(
                      labelText: AppStrings.pin,
                      hintText: AppStrings.enterPin,
                      prefixIcon: const Icon(Icons.lock_outline),
                      suffixIcon: IconButton(
                        icon: Icon(
                          _obscurePin
                              ? Icons.visibility_outlined
                              : Icons.visibility_off_outlined,
                        ),
                        onPressed: () =>
                            setState(() => _obscurePin = !_obscurePin),
                      ),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    onSubmitted: (_) => widget.isSettingPin ? null : _submit(),
                  ),
                  if (widget.isSettingPin) ...[
                    const SizedBox(height: 16),
                    TextField(
                      controller: _confirmController,
                      obscureText: _obscureConfirm,
                      keyboardType: TextInputType.number,
                      maxLength: 8,
                      decoration: InputDecoration(
                        labelText: AppStrings.confirmPin,
                        hintText: AppStrings.reenterPin,
                        prefixIcon: const Icon(Icons.lock_outline),
                        suffixIcon: IconButton(
                          icon: Icon(
                            _obscureConfirm
                                ? Icons.visibility_outlined
                                : Icons.visibility_off_outlined,
                          ),
                          onPressed: () => setState(
                            () => _obscureConfirm = !_obscureConfirm,
                          ),
                        ),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      onSubmitted: (_) => _submit(),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      AppStrings.pinLengthHint,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                  const SizedBox(height: 28),
                  FilledButton(
                    onPressed: _isLoading ? null : _submit,
                    style: FilledButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 16),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    child: _isLoading
                        ? const SizedBox(
                            height: 20,
                            width: 20,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : Text(
                            widget.isSettingPin
                                ? AppStrings.setPin
                                : AppStrings.unlock,
                            style: const TextStyle(fontSize: 16),
                          ),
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
