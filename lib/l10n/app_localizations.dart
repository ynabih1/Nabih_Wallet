import 'package:flutter/material.dart';

class AppLocalizations {
  final Locale locale;

  AppLocalizations(this.locale);

  static AppLocalizations of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations)!;
  }

  static const LocalizationsDelegate<AppLocalizations> delegate =
      _AppLocalizationsDelegate();

  static final Map<String, Map<String, String>> _localizedValues = {
    'en': {
      'appName': 'Nabih Wallet',

      // Transactions, Analytics & PDF
      'transactions': 'Transactions',
      'noTransactionsInPeriod': 'No transactions in this period',
      'noTransactionsHint':
          'Tap the + button below to record your first transaction',
      'noExpensesInPeriod': 'No expenses in this period',
      'unknownCategory': 'Unknown Category',
      'week': 'Week',
      'month': 'Month',
      'allTime': 'All Time',
      'today': 'Today',
      'yesterday': 'Yesterday',
      'spent': 'Spent',
      'expenses': 'Expenses',
      'weeklyTrend': 'Weekly Trend',
      'topCategories': 'Top Categories',
      'viewAllCount': 'View All ({})',
      'showLess': 'Show Less',
      'editTransaction': 'Edit Transaction',
      'deleteTransaction': 'Delete Transaction',
      'deleteTransactionConfirm':
          'Are you sure you want to delete this transaction?',
      'transactionDeleted': 'Transaction deleted',
      'transactionUpdated': 'Transaction updated',
      'transactionAdded': 'Transaction added successfully',
      'amount': 'Amount',
      'category': 'Category',
      'date': 'Date',
      'noteOptional': 'Note (optional)',
      'saveChanges': 'Save Changes',
      'exportPdf': 'Export PDF',
      'exportExpenseReport': 'Export Expense Report',
      'exportScope': 'Report Scope',
      'selectedMonth': 'Selected Month',
      'allMonths': 'All Months',
      'selectMonth': 'Select Month',
      'sharePdf': 'Share PDF',
      'savePdf': 'Save PDF',
      'pdfExportedSuccess': 'PDF report ready to share',
      'pdfSavedSuccess': 'PDF report saved successfully',
      'pdfExportFailed': 'Failed to export PDF: {}',
      'noExpensesToExport': 'No transactions available to export',

      // Debts
      'debts': 'Debts',
      'noDebtsYet': 'No debts yet',
      'addFirstDebt': 'Add your first debt to start tracking',
      'totalDebts': 'Total Debts',
      'acrossDebts': 'across {} debt(s)',
      'addDebt': 'Add Debt',
      'deleteDebt': 'Delete Debt',
      'deleteDebtQuestion': 'Delete Debt?',
      'deleteDebtConfirm': 'Are you sure you want to delete this debt?',
      'deleteDebtWithPaymentsWarning':
          'This debt has {} record(s). Deleting this debt will also delete all associated records.',
      'debtDeleted': 'Debt deleted',
      'debtAndPaymentsDeleted': 'Debt and {} record(s) deleted',
      'debtName': 'Debt Name',
      'initialBalance': 'Initial Amount',
      'initial': 'Initial',
      'debtType': 'Debt Type',
      'paid': 'Paid',
      'paymentCount': '{} Record(s)',
      'recordPayment': 'Record Payment',
      'addToDebt': 'Add Amount',
      'paymentRecorded': 'Payment recorded',
      'amountAdded': 'Amount added',
      'pay': 'Pay',
      'paidOff': 'Paid Off',
      'remaining': 'Remaining',
      'paymentHistory': 'Payment History',
      'noPaymentsYet': 'No payments recorded yet',
      'deletePayment': 'Delete Record?',
      'deletePaymentConfirm': 'Are you sure you want to delete this record?',
      'paymentDeleted': 'Record deleted',
      'fullAmount': 'Full',
      'debtTypePersonal': 'Personal',
      'debtTypeLoan': 'Loan',
      'debtTypeCard': 'Card',
      'debtTypeInstallment': 'Installment',
      'debtTypeBusiness': 'Business',

      // Overview
      'overview': 'Overview',
      'currentBalance': 'Current Balance',
      'thisMonthSpent': 'This Month Spent',
      'thisMonthIncome': 'This Month Income',
      'viewAll': 'View All',
      'ofBudget': 'of {} budget',
      'todaysBudgetRemaining': 'Today\'s Budget Remaining',
      'budgetBreakdown': 'Budget Breakdown',
      'baseDailyAllowance': 'Base Daily Allowance',
      'rolloverFromPreviousDays': 'Rollover from Previous Days',
      'todaysIncome': 'Today\'s Income',
      'todaysSpending': 'Today\'s Spending',
      'remainingBudget': 'Remaining Budget',
      'setBudgetHint': 'Add an income transaction to track your daily budget',
      'howItWorks': 'How it works',
      'budgetExplanationText':
          'Your base daily allowance is calculated from your remaining balance divided by days left.\n\n'
          'When you spend less than your allowance, the savings roll over to the next day as a bonus.\n\n'
          'If you overspend, your rollover resets to zero, but your base allowance adjusts automatically based on your new balance.\n\n'
          'Today\'s income immediately increases your available budget for today.',
      'ended': 'Ended',

      // Home & Navigation
      'settings': 'Settings',
      'addTransaction': 'Add Transaction',

      // Security & PIN
      'security': 'Security',
      'biometricLock': 'Lock',
      'appIsLockedWith': 'App is locked with',
      'requireToOpenApp': 'Require {} to open app',
      'authenticateToEnable': 'Authenticate to enable biometric lock',
      'authenticationEnabled': '{} authentication enabled',
      'authenticationDisabled': '{} authentication disabled',
      'authenticationFailed': 'Authentication failed: {}',
      'authenticateToAccess': 'Authenticate to access your finances',
      'authenticate': 'Authenticate',
      'usePinInstead': 'Use PIN instead',
      'authenticationFailedTitle': 'Authentication Failed',
      'biometricFailedMessage':
          'Biometric authentication failed. Try again or use your PIN.',
      'usePin': 'Use PIN',
      'retry': 'Retry',
      'createPin': 'Create a PIN',
      'enterYourPin': 'Enter your PIN',
      'setPinFallbackDesc':
          'Set a PIN as a fallback for biometric authentication',
      'usePinToUnlock': 'Use your PIN to unlock Nabih Wallet',
      'pin': 'PIN',
      'enterPin': 'Enter PIN',
      'confirmPin': 'Confirm PIN',
      'reenterPin': 'Re-enter PIN',
      'pinLengthHint': 'PIN must be 4–8 digits',
      'setPin': 'Set PIN',
      'unlock': 'Unlock',
      'pleaseEnterPin': 'Please enter a PIN',
      'pinMinLengthError': 'PIN must be at least 4 digits',
      'pinsDoNotMatch': 'PINs do not match',
      'incorrectPin': 'Incorrect PIN. Please try again.',

      // Appearance
      'appearance': 'Appearance',
      'theme': 'Theme',
      'materialYou': 'Material You',
      'usingSystemColors': 'Using system colors',
      'usingDefaultColors': 'Using default colors',
      'dynamicColorsEnabled': 'Dynamic colors enabled',
      'dynamicColorsDisabled': 'Dynamic colors disabled',
      'chooseTheme': 'Choose Theme',
      'light': 'Light',
      'dark': 'Dark',
      'system': 'System',
      'alwaysUseLightTheme': 'Always use light theme',
      'alwaysUseDarkTheme': 'Always use dark theme',
      'followSystemSettings': 'Follow system settings',
      'themeChangedTo': 'Theme changed to {}',

      // Language
      'language': 'Language',
      'changeLanguage': 'Change Language',
      'currentLanguage': 'Current language',
      'english': 'English',
      'arabic': 'Arabic',
      'languageChangedTo': 'Language changed to {}',

      // Categories
      'categories': 'Categories',
      'manageCategories': 'Manage Categories',
      'categoriesCount': '{} categories',
      'addCategory': 'Add Category',
      'editCategory': 'Edit Category',
      'categoryName': 'Category Name',
      'expense': 'Expense',
      'income': 'Income',
      'icon': 'Icon',
      'color': 'Color',
      'deleteCategory': 'Delete Category?',
      'deleteCategoryConfirm':
          'Are you sure you want to delete "{}"?\n\nTransactions with this category will not be deleted, but will need to be recategorized.',
      'categoryDeleted': 'Category deleted',
      'categoryAddedSuccess': 'Category added successfully',
      'categoryUpdatedSuccess': 'Category updated successfully',
      'pleaseEnterCategoryName': 'Please enter a category name',
      'expenseCategories': 'EXPENSE CATEGORIES',
      'incomeCategories': 'INCOME CATEGORIES',
      'add': 'Add',
      'update': 'Update',
      'edit': 'Edit',
      'delete': 'Delete',
      'saveToDevice': 'Save File',
      'share': 'Share',

      // Data Management
      'dataManagement': 'Data Management',
      'exportData': 'Export Data',
      'importData': 'Import Data',
      'saveDataBackup': 'Save your data as a backup file',
      'restoreFromBackup': 'Restore from a backup file',
      'dataExportedSuccess': 'Data exported successfully',
      'dataImportedSuccess': 'Data imported successfully',
      'exportFailed': 'Failed to export data: {}',
      'importFailed': 'Failed to import data: {}',
      'invalidBackupFile': 'Invalid backup file format',
      'importDataQuestion': 'Import Data?',
      'importWarning':
          'This will replace all your current data with the data from the backup file. This action cannot be undone.\n\nConsider exporting your current data first.',
      'exportFunctionNotAvailable': 'Export function not available',
      'import': 'Import',

      // Danger Zone
      'dangerZone': 'Danger Zone',
      'resetAllData': 'Reset All Data',
      'deleteAllTransactions': 'Delete all transactions and debts',
      'resetDataQuestion': 'Reset All Data?',
      'resetWarning':
          'Are you sure you want to delete all data? This action cannot be undone.\n\nConsider exporting your data first as a backup.',
      'reset': 'Reset',
      'cancel': 'Cancel',
      'close': 'Close',

      // Budget Period
      'budgetPeriodEnded': 'Budget Period Ended',
      'budgetEndedOn':
          'Your budget period ended on {}. Please set a new end date to continue using the app.',
      'exitApp': 'Exit App',
      'setNewDate': 'Set New Date',
      'setNewEndDate': 'Set New End Date',
      'selected': 'Selected',
      'chooseDate': 'Choose Date',
      'confirm': 'Confirm',
      'finalBalance': 'Final Balance',
      'startingBudget': 'Starting Budget',
      'periodSummary': 'Period Summary',
      'stayedWithinBudget': 'Final balance (you stayed within budget!)',
      'overspent': 'Final balance (overspent)',
      'periodEndedSuccess':
          'Your budget period has ended. Great job staying within budget!',
      'periodEndedOverspent':
          'Your budget period has ended. You went over budget, but that\'s okay - use this as learning for next time.',
    },
    'ar': {
      'appName': 'Nabih Wallet',

      // Transactions, Analytics & PDF
      'transactions': 'المعاملات',
      'noTransactionsInPeriod': 'لا توجد معاملات في هذه الفترة',
      'noTransactionsHint': 'اضغط على زر + بالأسفل لتسجيل أول معاملة',
      'noExpensesInPeriod': 'لا توجد مصروفات في هذه الفترة',
      'unknownCategory': 'فئة غير معروفة',
      'week': 'أسبوع',
      'month': 'شهر',
      'allTime': 'الكل',
      'today': 'اليوم',
      'yesterday': 'أمس',
      'spent': 'المصروف',
      'expenses': 'المصروفات',
      'weeklyTrend': 'الاتجاه الأسبوعي',
      'topCategories': 'أعلى الفئات',
      'viewAllCount': 'عرض الكل ({})',
      'showLess': 'عرض أقل',
      'editTransaction': 'تعديل المعاملة',
      'deleteTransaction': 'حذف المعاملة',
      'deleteTransactionConfirm': 'هل أنت متأكد من حذف هذه المعاملة؟',
      'transactionDeleted': 'تم حذف المعاملة',
      'transactionUpdated': 'تم تحديث المعاملة',
      'transactionAdded': 'تمت إضافة المعاملة بنجاح',
      'amount': 'المبلغ',
      'category': 'الفئة',
      'date': 'التاريخ',
      'noteOptional': 'ملاحظة (اختياري)',
      'saveChanges': 'حفظ التغييرات',
      'exportPdf': 'تصدير PDF',
      'exportExpenseReport': 'تصدير تقرير المصروفات',
      'exportScope': 'نطاق التقرير',
      'selectedMonth': 'شهر محدد',
      'allMonths': 'جميع الشهور',
      'selectMonth': 'اختر الشهر',
      'sharePdf': 'مشاركة PDF',
      'savePdf': 'حفظ PDF',
      'pdfExportedSuccess': 'تم تجهيز تقرير PDF للمشاركة',
      'pdfSavedSuccess': 'تم حفظ تقرير PDF بنجاح',
      'pdfExportFailed': 'فشل تصدير ملف PDF: {}',
      'noExpensesToExport': 'لا توجد معاملات متاحة للتصدير',

      // Debts
      'debts': 'الديون',
      'noDebtsYet': 'لا توجد ديون بعد',
      'addFirstDebt': 'أضف أول دين للبدء في المتابعة والتسديد',
      'totalDebts': 'إجمالي الديون',
      'acrossDebts': 'عبر {} دين',
      'addDebt': 'إضافة دين',
      'deleteDebt': 'حذف الدين',
      'deleteDebtQuestion': 'حذف الدين؟',
      'deleteDebtConfirm': 'هل أنت متأكد من حذف هذا الدين؟',
      'deleteDebtWithPaymentsWarning':
          'يحتوي هذا الدين على {} سجل. حذف الدين سيحذف جميع الدفعات المرتبطة به أيضاً.',
      'debtDeleted': 'تم حذف الدين',
      'debtAndPaymentsDeleted': 'تم حذف الدين و {} سجل',
      'debtName': 'اسم الدين',
      'initialBalance': 'المبلغ الابتدائي',
      'initial': 'الابتدائي',
      'debtType': 'نوع الدين',
      'paid': 'المدفوع',
      'paymentCount': '{} دفعة',
      'recordPayment': 'تسديد دفعة',
      'addToDebt': 'زيادة الدين',
      'paymentRecorded': 'تم تسجيل الدفعة بنجاح',
      'amountAdded': 'تمت إضافة المبلغ للدين',
      'pay': 'تسديد',
      'paidOff': 'مسدد بالكامل',
      'remaining': 'المتبقي',
      'paymentHistory': 'سجل الدفعات',
      'noPaymentsYet': 'لا توجد دفعات مسجلة بعد',
      'deletePayment': 'حذف السجل؟',
      'deletePaymentConfirm': 'هل أنت متأكد من حذف هذا السجل؟',
      'paymentDeleted': 'تم حذف السجل',
      'fullAmount': 'كامل المتبقي',
      'debtTypePersonal': 'شخصي',
      'debtTypeLoan': 'قرض',
      'debtTypeCard': 'بطاقة ائتمان',
      'debtTypeInstallment': 'قسط',
      'debtTypeBusiness': 'عمل',

      // Overview
      'overview': 'نظرة عامة',
      'currentBalance': 'الرصيد الحالي',
      'thisMonthSpent': 'مصروف الشهر',
      'thisMonthIncome': 'دخل الشهر',
      'viewAll': 'عرض الكل',
      'ofBudget': 'من ميزانية {}',
      'todaysBudgetRemaining': 'المتبقي من ميزانية اليوم',
      'budgetBreakdown': 'تفاصيل الميزانية',
      'baseDailyAllowance': 'المخصص اليومي الأساسي',
      'rolloverFromPreviousDays': 'المُرحّل من الأيام السابقة',
      'todaysIncome': 'دخل اليوم',
      'todaysSpending': 'مصروفات اليوم',
      'remainingBudget': 'الميزانية المتبقية',
      'setBudgetHint': 'أضف معاملة دخل لمتابعة ميزانيتك اليومية',
      'howItWorks': 'كيف يعمل؟',
      'budgetExplanationText':
          'يُحسب المخصص اليومي الأساسي بقسمة الرصيد المتبقي على عدد الأيام المتبقية.\n\n'
          'عند إنفاق أقل من المخصص اليومي، يُرحّل الفائض كرصيد إضافي لليوم التالي.\n\n'
          'إذا تجاوزت الحد اليومي، يعود الفائض إلى الصفر ويتعدل المخصص الأساسي تلقائياً حسب رصيدك الجديد.\n\n'
          'دخل اليوم يرفع ميزانيتك المتاحة لليوم فوراً.',
      'ended': 'انتهت',

      // Home & Navigation
      'settings': 'الإعدادات',
      'addTransaction': 'إضافة معاملة',

      // Security & PIN
      'security': 'الأمان',
      'biometricLock': 'قفل',
      'appIsLockedWith': 'التطبيق مقفل باستخدام',
      'requireToOpenApp': 'طلب {} لفتح التطبيق',
      'authenticateToEnable': 'قم بالمصادقة لتفعيل القفل البيومتري',
      'authenticationEnabled': 'تم تفعيل مصادقة {}',
      'authenticationDisabled': 'تم إيقاف مصادقة {}',
      'authenticationFailed': 'فشلت المصادقة: {}',
      'authenticateToAccess': 'قم بالمصادقة للوصول إلى محفظتك',
      'authenticate': 'مصادقة',
      'usePinInstead': 'استخدام رمز PIN بدلاً من ذلك',
      'authenticationFailedTitle': 'فشلت المصادقة',
      'biometricFailedMessage':
          'فشلت المصادقة البيومترية. حاول مرة أخرى أو استخدم رمز PIN.',
      'usePin': 'استخدام PIN',
      'retry': 'إعادة المحاولة',
      'createPin': 'إنشاء رمز PIN',
      'enterYourPin': 'أدخل رمز PIN',
      'setPinFallbackDesc': 'أنشئ رمز PIN كبديل للمصادقة البيومترية',
      'usePinToUnlock': 'استخدم رمز PIN لفتح Nabih Wallet',
      'pin': 'رمز PIN',
      'enterPin': 'أدخل رمز PIN',
      'confirmPin': 'تأكيد رمز PIN',
      'reenterPin': 'أعد إدخال رمز PIN',
      'pinLengthHint': 'يجب أن يتكون الرمز من 4 إلى 8 أرقام',
      'setPin': 'تعيين الرمز',
      'unlock': 'فتح القفل',
      'pleaseEnterPin': 'يرجى إدخال رمز PIN',
      'pinMinLengthError': 'يجب أن يكون الرمز 4 أرقام على الأقل',
      'pinsDoNotMatch': 'رمزا PIN غير متطابقين',
      'incorrectPin': 'رمز PIN غير صحيح. حاول مرة أخرى.',

      // Appearance
      'appearance': 'المظهر',
      'theme': 'السمة',
      'materialYou': 'ألوان النظام (Material You)',
      'usingSystemColors': 'استخدام ألوان النظام',
      'usingDefaultColors': 'استخدام الألوان الافتراضية',
      'dynamicColorsEnabled': 'تم تفعيل الألوان الديناميكية',
      'dynamicColorsDisabled': 'تم إيقاف الألوان الديناميكية',
      'chooseTheme': 'اختر السمة',
      'light': 'فاتح',
      'dark': 'داكن',
      'system': 'النظام',
      'alwaysUseLightTheme': 'استخدام المظهر الفاتح دائماً',
      'alwaysUseDarkTheme': 'استخدام المظهر الداكن دائماً',
      'followSystemSettings': 'اتّباع إعدادات النظام',
      'themeChangedTo': 'تم تغيير السمة إلى {}',

      // Language
      'language': 'اللغة',
      'changeLanguage': 'تغيير اللغة',
      'currentLanguage': 'اللغة الحالية',
      'english': 'الإنجليزية',
      'arabic': 'العربية',
      'languageChangedTo': 'تم تغيير اللغة إلى {}',

      // Categories
      'categories': 'الفئات',
      'manageCategories': 'إدارة الفئات',
      'categoriesCount': '{} فئة',
      'addCategory': 'إضافة فئة',
      'editCategory': 'تعديل الفئة',
      'categoryName': 'اسم الفئة',
      'expense': 'مصروف',
      'income': 'الدخل',
      'icon': 'الأيقونة',
      'color': 'اللون',
      'deleteCategory': 'حذف الفئة؟',
      'deleteCategoryConfirm':
          'هل أنت متأكد من حذف "{}"؟\n\nلن تُحذف المعاملات المرتبطة بهذه الفئة، ولكن ستحتاج لإعادة تصنيفها.',
      'categoryDeleted': 'تم حذف الفئة',
      'categoryAddedSuccess': 'تمت إضافة الفئة بنجاح',
      'categoryUpdatedSuccess': 'تم تحديث الفئة بنجاح',
      'pleaseEnterCategoryName': 'يرجى إدخال اسم الفئة',
      'expenseCategories': 'فئات المصروفات',
      'incomeCategories': 'فئات الدخل',
      'add': 'إضافة',
      'update': 'تحديث',
      'edit': 'تعديل',
      'delete': 'حذف',
      'saveToDevice': 'حفظ على الجهاز',
      'share': 'مشاركة',

      // Data Management
      'dataManagement': 'إدارة البيانات',
      'exportData': 'تصدير البيانات',
      'importData': 'استيراد البيانات',
      'saveDataBackup': 'حفظ بياناتك كملف نسخة احتياطية',
      'restoreFromBackup': 'استعادة البيانات من نسخة احتياطية',
      'dataExportedSuccess': 'تم تصدير البيانات بنجاح',
      'dataImportedSuccess': 'تم استيراد البيانات بنجاح',
      'exportFailed': 'فشل تصدير البيانات: {}',
      'importFailed': 'فشل استيراد البيانات: {}',
      'invalidBackupFile': 'تنسيق ملف النسخة الاحتياطية غير صالح',
      'importDataQuestion': 'استيراد البيانات؟',
      'importWarning':
          'سيتم استبدال جميع بياناتك الحالية ببيانات النسخة الاحتياطية. لا يمكن التراجع عن هذا الإجراء.\n\nيُفضل تصدير بياناتك الحالية أولاً.',
      'exportFunctionNotAvailable': 'ميزة التصدير غير متاحة',
      'import': 'استيراد',

      // Danger Zone
      'dangerZone': 'منطقة الخطر',
      'resetAllData': 'إعادة ضبط جميع البيانات',
      'deleteAllTransactions': 'حذف جميع المعاملات والديون',
      'resetDataQuestion': 'إعادة ضبط جميع البيانات؟',
      'resetWarning':
          'هل أنت متأكد من حذف جميع البيانات؟ لا يمكن التراجع عن هذا الإجراء.\n\nيُفضل تصدير نسخة احتياطية أولاً.',
      'reset': 'إعادة ضبط',
      'cancel': 'إلغاء',
      'close': 'إغلاق',

      // Budget Period
      'budgetPeriodEnded': 'انتهت فترة الميزانية',
      'budgetEndedOn':
          'انتهت فترة ميزانيتك في {}. يرجى تحديد تاريخ انتهاء جديد للمتابعة.',
      'exitApp': 'الخروج من التطبيق',
      'setNewDate': 'تحديد تاريخ جديد',
      'setNewEndDate': 'تحديد تاريخ انتهاء جديد',
      'selected': 'المحدد',
      'chooseDate': 'اختر التاريخ',
      'confirm': 'تأكيد',
      'finalBalance': 'الرصيد النهائي',
      'startingBudget': 'الميزانية الابتدائية',
      'periodSummary': 'ملخص الفترة',
      'stayedWithinBudget': 'الرصيد النهائي (التزمت بالميزانية!)',
      'overspent': 'الرصيد النهائي (تجاوزت الميزانية)',
      'periodEndedSuccess': 'انتهت فترة الميزانية. أحسنت بالالتزام بالميزانية!',
      'periodEndedOverspent':
          'انتهت فترة الميزانية. لقد تجاوزت الميزانية، لا بأس يمكنك الاستفادة من ذلك في الفترة القادمة.',
    },
  };

  String translate(String key) {
    return _localizedValues[locale.languageCode]?[key] ??
        _localizedValues['en']?[key] ??
        key;
  }
}

class _AppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  bool isSupported(Locale locale) {
    return ['en', 'ar'].contains(locale.languageCode);
  }

  @override
  Future<AppLocalizations> load(Locale locale) async {
    return AppLocalizations(locale);
  }

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}
