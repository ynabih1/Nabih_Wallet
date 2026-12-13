import 'dart:convert';
import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart' hide Category;
import 'package:flutter/material.dart';
import 'package:local_auth/local_auth.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:wallet/constants/app_strings.dart';
import 'package:wallet/helper/icon.dart';
import 'package:wallet/home.dart';
import 'package:wallet/model.dart';
import 'package:wallet/theme/app_theme.dart';
import 'package:wallet/widgets/home_widget_helper.dart';

class AppController extends StatefulWidget {
  const AppController({super.key});

  @override
  State<AppController> createState() => _AppControllerState();
}

class _AppControllerState extends State<AppController> {
  String _currency = 'EGP';
  String _currencySymbol = 'ج.م';
  DateTime _finalDate = DateTime.now().add(const Duration(days: 30));
  List<Transaction> _transactions = [];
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

  Future<void> _loadData() async {
    final prefs = await SharedPreferences.getInstance();
    bool needsInitialSave = false;

    final savedCurrency = prefs.getString('currency') ?? 'EGP';
    final savedSymbol = prefs.getString('currencySymbol') ?? 'ج.م';
    final biometricEnabled = prefs.getBool('biometric_enabled') ?? false;
    final hashedPin = prefs.getString('auth_pin_hash');

    final dateString = prefs.getString('finalDate');
    DateTime finalDate;
    if (dateString != null) {
      finalDate = DateTime.tryParse(dateString) ??
          DateTime.now().add(const Duration(days: 30));
    } else {
      finalDate = DateTime.now().add(const Duration(days: 30));
      needsInitialSave = true;
    }

    List<Category> categories;
    final categoriesJson = prefs.getString('categories');
    if (categoriesJson != null) {
      final List<dynamic> decoded = json.decode(categoriesJson);
      categories = decoded.map((e) => Category.fromJson(e)).toList();
    } else {
      categories = _getDefaultCategories();
      needsInitialSave = true;
    }

    final transferCatIds = categories
        .where((c) => c.name.trim().toLowerCase() == 'transfer')
        .map((c) => c.id)
        .toSet();

    List<Transaction> transactions = [];
    final transactionsJson = prefs.getString('transactions');
    if (transactionsJson != null) {
      final List<dynamic> decoded = json.decode(transactionsJson);
      transactions = decoded.map((e) {
        final tx = Transaction.fromJson(e);
        if (!tx.isLegacyTransfer && transferCatIds.contains(tx.categoryId)) {
          return Transaction(
            id: tx.id,
            amount: tx.amount,
            isIncome: tx.isIncome,
            date: tx.date,
            categoryId: tx.categoryId,
            note: tx.note,
            isLegacyTransfer: true,
          );
        }
        return tx;
      }).toList();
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
      debtTransactions =
          decoded.map((e) => DebtTransaction.fromJson(e)).toList();
    }

    setState(() {
      _currency = savedCurrency;
      _currencySymbol = savedSymbol;
      _finalDate = finalDate;
      _transactions = transactions;
      _categories = categories;
      _debts = debts;
      _debtTransactions = debtTransactions;
      _biometricEnabled = biometricEnabled;
      _hashedPin = hashedPin;
      _isLoading = false;
    });

    if (needsInitialSave) {
      await _saveData();
    } else {
      await _syncHomeWidget();
    }

    if (_biometricEnabled) {
      _authenticateUser();
    } else {
      setState(() => _isAuthenticated = true);
    }
  }

  bool _isTransferTransaction(Transaction tx) {
    if (tx.isLegacyTransfer) return true;
    final cat = _categories.where((c) => c.id == tx.categoryId).firstOrNull;
    return cat != null && cat.name.trim().toLowerCase() == 'transfer';
  }

  double _calculateCurrentMonthRemaining() {
    final now = _debugCurrentDate ?? DateTime.now();
    return _transactions.fold<double>(0.0, (sum, t) {
      if (_isTransferTransaction(t)) return sum;
      if (t.date.year != now.year || t.date.month != now.month) return sum;
      return sum + (t.isIncome ? t.amount : -t.amount);
    });
  }

  Future<void> _syncHomeWidget() async {
    await HomeWidgetHelper.updateBalance(
      balance: _calculateCurrentMonthRemaining(),
      currencySymbol: _currencySymbol,
    );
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
            SnackBar(content: Text(AppStrings.incorrectPin)),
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
          ),
        );
      }
      setState(() => _isPinFallback = true);
    }
  }

  void _showAuthenticationFailedDialog() {
    final colorScheme = Theme.of(context).colorScheme;
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => AlertDialog(
        icon: Icon(
          Symbols.lock_rounded,
          color: colorScheme.error,
          size: 44,
        ),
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
        icon: Symbols.restaurant_rounded,
        color: AppTheme.categoryOrange,
        isExpense: true,
      ),
      Category(
        id: '2',
        name: 'Transport',
        icon: Symbols.directions_car_rounded,
        color: AppTheme.categoryBlue,
        isExpense: true,
      ),
      Category(
        id: '3',
        name: 'Shopping',
        icon: Symbols.shopping_bag_rounded,
        color: AppTheme.categoryPurple,
        isExpense: true,
      ),
      Category(
        id: '4',
        name: 'Entertainment',
        icon: Symbols.movie_rounded,
        color: AppTheme.categoryPink,
        isExpense: true,
      ),
      Category(
        id: '5',
        name: 'Bills',
        icon: Symbols.receipt_long_rounded,
        color: AppTheme.categoryRed,
        isExpense: true,
      ),
      Category(
        id: '6',
        name: 'Health',
        icon: Symbols.medical_services_rounded,
        color: AppTheme.categoryGreen,
        isExpense: true,
      ),
      Category(
        id: '7',
        name: 'Salary',
        icon: Symbols.payments_rounded,
        color: AppTheme.categoryTeal,
        isExpense: false,
      ),
      Category(
        id: '8',
        name: 'Business',
        icon: Symbols.business_rounded,
        color: AppTheme.categoryIndigo,
        isExpense: false,
      ),
      Category(
        id: '9',
        name: 'Gifts',
        icon: Symbols.card_giftcard_rounded,
        color: AppTheme.categoryAmber,
        isExpense: false,
      ),
      Category(
        id: '11',
        name: 'Other',
        icon: Symbols.more_horiz_rounded,
        color: AppTheme.categoryGrey,
        isExpense: false,
      ),
    ];
  }

  Future<void> _saveData() async {
    final prefs = await SharedPreferences.getInstance();

    await prefs.setString('currency', _currency);
    await prefs.setString('currencySymbol', _currencySymbol);
    await prefs.setString('finalDate', _finalDate.toIso8601String());

    if (_hashedPin != null) {
      await prefs.setString('auth_pin_hash', _hashedPin!);
    }

    await _syncHomeWidget();

    await prefs.setString(
      'transactions',
      json.encode(_transactions.map((e) => e.toJson()).toList()),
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

  void _addDebtTransaction(DebtTransaction debtTx) {
    setState(() {
      _debtTransactions.add(debtTx);
    });
    _saveData();
  }

  void _deleteDebtTransaction(String debtTransactionId) {
    setState(() {
      _debtTransactions.removeWhere((t) => t.id == debtTransactionId);
    });
    _saveData();
  }

  Future<void> _resetApp() async {
    final prefs = await SharedPreferences.getInstance();
    final savedLang = prefs.getString('language_code');
    final savedTheme = prefs.getInt('theme_mode');
    final savedDynamic = prefs.getBool('use_dynamic_color_v2');

    await prefs.clear();
    if (savedLang != null) await prefs.setString('language_code', savedLang);
    if (savedTheme != null) await prefs.setInt('theme_mode', savedTheme);
    if (savedDynamic != null) {
      await prefs.setBool('use_dynamic_color_v2', savedDynamic);
    }

    setState(() {
      _currency = 'EGP';
      _currencySymbol = 'ج.م';
      _finalDate = DateTime.now().add(const Duration(days: 30));
      _transactions = [];
      _categories = _getDefaultCategories();
      _debts = [];
      _debtTransactions = [];
      _biometricEnabled = false;
      _hashedPin = null;
      _isPinFallback = false;
      _isAuthenticated = true;
    });
    await _saveData();
  }

  Future<String> _exportData() async {
    final visibleCategories = _categories
        .where((c) => c.name.trim().toLowerCase() != 'transfer')
        .toList();
    final visibleTransactions =
        _transactions.where((t) => !_isTransferTransaction(t)).toList();

    final data = {
      'app': 'Nabih Wallet',
      'version': '2.0',
      'exportDate': DateTime.now().toIso8601String(),
      'currency': _currency,
      'currencySymbol': _currencySymbol,
      'finalDate': _finalDate.toIso8601String(),
      'biometricEnabled': _biometricEnabled,
      'transactions': visibleTransactions.map((e) => e.toJson()).toList(),
      'categories': visibleCategories.map((e) => e.toJson()).toList(),
      'debts': _debts.map((e) => e.toJson()).toList(),
      'debtTransactions': _debtTransactions.map((e) => e.toJson()).toList(),
    };
    return json.encode(data);
  }

  Future<void> _importData(String jsonString) async {
    try {
      final data = json.decode(jsonString) as Map<String, dynamic>;

      if (data['schemaVersion'] != null) {
        final importedCategories = <Category>[];
        final transferCatIds = <String>{};

        if (data['categories'] is List) {
          for (final item in data['categories'] as List) {
            final map = item as Map<String, dynamic>;
            final cat = Category(
              id: map['id'].toString(),
              name: map['name']?.toString() ?? '',
              icon: IconHelper.getIcon(
                map['iconKey']?.toString() ?? 'category',
              ),
              color: AppTheme.categoryColorFromKey(
                map['colorKey']?.toString(),
              ),
              isExpense:
                  (map['type']?.toString().toUpperCase() ?? 'EXPENSE') ==
                      'EXPENSE',
            );
            if (cat.name.trim().toLowerCase() == 'transfer') {
              transferCatIds.add(cat.id);
            }
            importedCategories.add(cat);
          }
        }

        final importedTransactions = <Transaction>[];
        if (data['transactions'] is List) {
          for (final item in data['transactions'] as List) {
            final map = item as Map<String, dynamic>;
            final ts = (map['timestamp'] as num?)?.toInt();
            final id = map['id'].toString();
            final catId = map['categoryId'].toString();
            final txType = map['type']?.toString().toUpperCase() ?? 'EXPENSE';
            final isLegacyTransfer = txType == 'TRANSFER' ||
                transferCatIds.contains(catId) ||
                id.endsWith('_out') ||
                id.endsWith('_in');

            importedTransactions.add(
              Transaction(
                id: id,
                amount: (map['amount'] as num? ?? 0).toDouble(),
                isIncome: txType == 'INCOME',
                date: ts != null
                    ? DateTime.fromMillisecondsSinceEpoch(ts)
                    : DateTime.now(),
                categoryId: catId,
                note: map['note']?.toString() ?? '',
                isLegacyTransfer: isLegacyTransfer,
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
                icon: Symbols.payments_rounded,
                color: AppTheme.categoryTeal,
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
          _currency = 'EGP';
          _currencySymbol = 'ج.م';
          if (importedCategories.isNotEmpty) _categories = importedCategories;
          _transactions = importedTransactions;
          _debts = importedDebts;
          _debtTransactions = importedDebtTx;
        });

        await _saveData();
        return;
      }

      // Standard backup format (safely ignores legacy 'accounts' & 'totalBudget')
      List<Category> nextCategories = _categories;
      if (data['categories'] is List) {
        nextCategories = (data['categories'] as List)
            .map((e) => Category.fromJson(e as Map<String, dynamic>))
            .toList();
      }

      final transferCatIds = nextCategories
          .where((c) => c.name.trim().toLowerCase() == 'transfer')
          .map((c) => c.id)
          .toSet();

      List<Transaction> nextTransactions = _transactions;
      if (data['transactions'] is List) {
        nextTransactions = (data['transactions'] as List).map((e) {
          final tx = Transaction.fromJson(e as Map<String, dynamic>);
          if (!tx.isLegacyTransfer && transferCatIds.contains(tx.categoryId)) {
            return Transaction(
              id: tx.id,
              amount: tx.amount,
              isIncome: tx.isIncome,
              date: tx.date,
              categoryId: tx.categoryId,
              note: tx.note,
              isLegacyTransfer: true,
            );
          }
          return tx;
        }).toList();
      }

      List<Debt> nextDebts = _debts;
      if (data['debts'] is List) {
        nextDebts = (data['debts'] as List)
            .map((e) => Debt.fromJson(e as Map<String, dynamic>))
            .toList();
      }

      List<DebtTransaction> nextDebtTx = _debtTransactions;
      if (data['debtTransactions'] is List) {
        nextDebtTx = (data['debtTransactions'] as List)
            .map((e) => DebtTransaction.fromJson(e as Map<String, dynamic>))
            .toList();
      }

      setState(() {
        _currency = data['currency']?.toString() ?? _currency;
        _currencySymbol = data['currencySymbol']?.toString() ?? _currencySymbol;
        _biometricEnabled = data['biometricEnabled'] == true;

        if (data['finalDate'] != null) {
          _finalDate =
              DateTime.tryParse(data['finalDate'].toString()) ?? _finalDate;
        }

        _categories = nextCategories;
        _transactions = nextTransactions;
        _debts = nextDebts;
        _debtTransactions = nextDebtTx;
      });

      await _saveData();
    } catch (e) {
      throw Exception('Failed to import data: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    AppStrings.init(context);
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final appColors = AppColors.of(context);

    if (_isLoading) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    if (_biometricEnabled && _isPinFallback) {
      return _PinScreen(
        isSettingPin: _hashedPin == null,
        onPinEntered: _verifyPin,
        onBackToBiometric: () => setState(() => _isPinFallback = false),
      );
    }

    if (_biometricEnabled && !_isAuthenticated) {
      return Scaffold(
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(28.0),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Container(
                  width: 96,
                  height: 96,
                  decoration: BoxDecoration(
                    color: colorScheme.primaryContainer,
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    Symbols.lock_rounded,
                    size: 46,
                    fill: 1,
                    weight: 500,
                    color: colorScheme.onPrimaryContainer,
                  ),
                ),
                const SizedBox(height: 28),
                Text(
                  AppStrings.appName,
                  style: AppTypography.numeric(
                    fontSize: 30,
                    fontWeight: FontWeight.w800,
                    color: colorScheme.onSurface,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  AppStrings.authenticateToAccess,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: colorScheme.onSurfaceVariant,
                  ),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 56),
                FilledButton.tonalIcon(
                  onPressed: _authenticateUser,
                  icon: const Icon(Symbols.fingerprint_rounded, size: 20),
                  label: Text(AppStrings.authenticate),
                  style: FilledButton.styleFrom(
                    backgroundColor: appColors.secondaryContainerSolid,
                    foregroundColor: colorScheme.onSecondaryContainer,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 28,
                      vertical: 14,
                    ),
                    shape: const StadiumBorder(),
                  ),
                ),
                const SizedBox(height: 14),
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
      finalDate: _finalDate,
      transactions: _transactions,
      categories: _categories,
      debts: _debts,
      debtTransactions: _debtTransactions,
      onAddTransaction: _addTransaction,
      onDeleteTransaction: _deleteTransaction,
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
    );
  }
}

class _PinScreen extends StatefulWidget {
  final bool isSettingPin;
  final Future<void> Function(String pin) onPinEntered;
  final VoidCallback? onBackToBiometric;

  const _PinScreen({
    required this.isSettingPin,
    required this.onPinEntered,
    this.onBackToBiometric,
  });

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
        SnackBar(content: Text(message)),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    AppStrings.init(context);
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 32),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 360),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Center(
                    child: Container(
                      width: 80,
                      height: 80,
                      decoration: BoxDecoration(
                        color: colorScheme.primaryContainer,
                        shape: BoxShape.circle,
                      ),
                      child: Icon(
                        Symbols.pin_rounded,
                        size: 38,
                        color: colorScheme.onPrimaryContainer,
                      ),
                    ),
                  ),
                  const SizedBox(height: 20),
                  Text(
                    widget.isSettingPin
                        ? AppStrings.createPin
                        : AppStrings.enterYourPin,
                    textAlign: TextAlign.center,
                    style: theme.textTheme.headlineSmall?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    widget.isSettingPin
                        ? AppStrings.setPinFallbackDesc
                        : AppStrings.usePinToUnlock,
                    textAlign: TextAlign.center,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: colorScheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 32),
                  TextField(
                    controller: _pinController,
                    obscureText: _obscurePin,
                    keyboardType: TextInputType.number,
                    maxLength: 8,
                    autofocus: true,
                    style: AppTypography.numeric(
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                      color: colorScheme.onSurface,
                    ),
                    decoration: InputDecoration(
                      labelText: AppStrings.pin,
                      hintText: AppStrings.enterPin,
                      prefixIcon: const Icon(Symbols.lock_rounded),
                      suffixIcon: IconButton(
                        icon: Icon(
                          _obscurePin
                              ? Symbols.visibility_rounded
                              : Symbols.visibility_off_rounded,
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
                      style: AppTypography.numeric(
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                        color: colorScheme.onSurface,
                      ),
                      decoration: InputDecoration(
                        labelText: AppStrings.confirmPin,
                        hintText: AppStrings.reenterPin,
                        prefixIcon: const Icon(Symbols.lock_rounded),
                        suffixIcon: IconButton(
                          icon: Icon(
                            _obscureConfirm
                                ? Symbols.visibility_rounded
                                : Symbols.visibility_off_rounded,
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
                        color: colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                  const SizedBox(height: 24),
                  FilledButton(
                    onPressed: _isLoading ? null : _submit,
                    style: FilledButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 15),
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
                          ),
                  ),
                  if (!widget.isSettingPin &&
                      widget.onBackToBiometric != null) ...[
                    const SizedBox(height: 12),
                    TextButton(
                      onPressed: widget.onBackToBiometric,
                      child: Text(AppStrings.authenticate),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
