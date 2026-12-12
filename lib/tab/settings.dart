import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart' hide Category;
import 'package:flutter/material.dart';
import 'package:local_auth/local_auth.dart';
// ignore: depend_on_referenced_packages
import 'package:path_provider/path_provider.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:wallet/constants/app_strings.dart';
import 'package:wallet/manager/language_manager.dart';
import 'package:wallet/manager/theme_manager.dart';
import 'package:wallet/model.dart';

class SettingsTab extends StatefulWidget {
  final Future<void> Function(String)? onImportData;
  final Future<String> Function()? onExportData;
  final VoidCallback? onReset;
  final bool? biometricEnabled;
  final Function(bool)? onBiometricChanged;
  final List<Category>? categories;
  final Function(Category)? onAddCategory;
  final Function(Category)? onUpdateCategory;
  final Function(String)? onDeleteCategory;

  const SettingsTab({
    super.key,
    this.onImportData,
    this.onExportData,
    this.onReset,
    this.biometricEnabled,
    this.onBiometricChanged,
    this.categories,
    this.onAddCategory,
    this.onUpdateCategory,
    this.onDeleteCategory,
  });

  @override
  State<SettingsTab> createState() => _SettingsTabState();
}

class _SettingsTabState extends State<SettingsTab> {
  final LocalAuthentication _localAuth = LocalAuthentication();
  bool _biometricAvailable = false;
  String _biometricType = '';

  @override
  void initState() {
    super.initState();
    _checkBiometricAvailability();
  }

  Future<void> _checkBiometricAvailability() async {
    try {
      if (kIsWeb) {
        setState(() => _biometricAvailable = false);
        return;
      }
      final canAuth = await _localAuth.canCheckBiometrics;
      final isDeviceSupported = await _localAuth.isDeviceSupported();
      if (canAuth && isDeviceSupported) {
        final available = await _localAuth.getAvailableBiometrics();
        String type = 'Biometric';
        if (available.contains(BiometricType.face)) {
          type = 'Face ID';
        } else if (available.contains(BiometricType.fingerprint)) {
          type = 'Fingerprint';
        } else if (available.contains(BiometricType.iris)) {
          type = 'Iris';
        }
        if (mounted) {
          setState(() {
            _biometricAvailable = true;
            _biometricType = type;
          });
        }
      } else if (mounted) {
        setState(() => _biometricAvailable = false);
      }
    } catch (_) {
      if (mounted) setState(() => _biometricAvailable = false);
    }
  }

  Future<void> _toggleBiometric(bool value) async {
    if (value) {
      try {
        final authenticated = await _localAuth.authenticate(
          localizedReason: AppStrings.authenticateToEnable,
          options: const AuthenticationOptions(
            stickyAuth: true,
            biometricOnly: false,
          ),
        );
        if (authenticated && mounted) {
          widget.onBiometricChanged?.call(true);
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                AppStrings.format(AppStrings.authenticationEnabled, [
                  _biometricType,
                ]),
              ),
              backgroundColor: Colors.green,
              duration: const Duration(seconds: 2),
            ),
          );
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
              backgroundColor: Colors.red,
              duration: const Duration(seconds: 3),
            ),
          );
        }
      }
    } else {
      widget.onBiometricChanged?.call(false);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              AppStrings.format(AppStrings.authenticationDisabled, [
                _biometricType,
              ]),
            ),
            duration: const Duration(seconds: 2),
          ),
        );
      }
    }
  }

  String _localizedThemeLabel(ThemeMode mode) {
    switch (mode) {
      case ThemeMode.light:
        return AppStrings.light;
      case ThemeMode.dark:
        return AppStrings.dark;
      case ThemeMode.system:
        return AppStrings.system;
    }
  }

  @override
  Widget build(BuildContext context) {
    AppStrings.init(context);
    final theme = Theme.of(context);

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
      children: [
        if (_biometricAvailable) ...[
          _buildSectionLabel(
            theme,
            Icons.security_outlined,
            AppStrings.security,
          ),
          const SizedBox(height: 8),
          Material(
            color: theme.colorScheme.secondaryContainer.withOpacity(0.5),
            borderRadius: BorderRadius.circular(20),
            clipBehavior: Clip.antiAlias,
            child: SwitchListTile(
              secondary: _iconBox(
                theme,
                Icons.fingerprint,
                theme.colorScheme.primary,
              ),
              title: Text('$_biometricType ${AppStrings.biometricLock}'),
              subtitle: Text(
                (widget.biometricEnabled ?? false)
                    ? '${AppStrings.appIsLockedWith} $_biometricType'
                    : AppStrings.format(AppStrings.requireToOpenApp, [
                        _biometricType,
                      ]),
              ),
              value: widget.biometricEnabled ?? false,
              onChanged: widget.onBiometricChanged != null
                  ? _toggleBiometric
                  : null,
            ),
          ),
          const SizedBox(height: 20),
        ],

        _buildSectionLabel(
          theme,
          Icons.palette_outlined,
          AppStrings.appearance,
        ),
        const SizedBox(height: 8),
        _buildAppearanceSection(context, theme),
        const SizedBox(height: 20),

        _buildSectionLabel(theme, Icons.language_outlined, AppStrings.language),
        const SizedBox(height: 8),
        _buildLanguageSection(context, theme),
        const SizedBox(height: 20),

        if (widget.categories != null) ...[
          _buildSectionLabel(
            theme,
            Icons.category_outlined,
            AppStrings.categories,
          ),
          const SizedBox(height: 8),
          Material(
            color: theme.colorScheme.secondaryContainer.withOpacity(0.5),
            borderRadius: BorderRadius.circular(20),
            clipBehavior: Clip.antiAlias,
            child: ListTile(
              leading: _iconBox(
                theme,
                Icons.edit_outlined,
                theme.colorScheme.primary,
              ),
              title: Text(AppStrings.manageCategories),
              subtitle: Text(
                AppStrings.format(AppStrings.categoriesCount, [
                  widget.categories!.length.toString(),
                ]),
              ),
              trailing: Icon(
                Icons.chevron_right,
                color: theme.colorScheme.onSurfaceVariant,
              ),
              onTap: () => _showCategoriesManagement(context),
            ),
          ),
          const SizedBox(height: 20),
        ],

        _buildSectionLabel(
          theme,
          Icons.cloud_outlined,
          AppStrings.dataManagement,
        ),
        const SizedBox(height: 8),
        Material(
          color: theme.colorScheme.secondaryContainer.withOpacity(0.5),
          borderRadius: BorderRadius.circular(20),
          clipBehavior: Clip.antiAlias,
          child: Column(
            children: [
              ListTile(
                leading: _iconBox(
                  theme,
                  Icons.upload_file,
                  Colors.green,
                  bgColor: Colors.green.withOpacity(0.12),
                ),
                title: Text(AppStrings.exportData),
                subtitle: Text(AppStrings.saveDataBackup),
                trailing: Icon(
                  Icons.chevron_right,
                  color: theme.colorScheme.onSurfaceVariant,
                ),
                onTap: () => _showExportOptionsSheet(context),
              ),
              Divider(
                height: 1,
                indent: 72,
                color: theme.colorScheme.outlineVariant.withOpacity(0.5),
              ),
              ListTile(
                leading: _iconBox(
                  theme,
                  Icons.download,
                  Colors.blue,
                  bgColor: Colors.blue.withOpacity(0.12),
                ),
                title: Text(AppStrings.importData),
                subtitle: Text(AppStrings.restoreFromBackup),
                trailing: Icon(
                  Icons.chevron_right,
                  color: theme.colorScheme.onSurfaceVariant,
                ),
                onTap: () => _handleImport(context),
              ),
            ],
          ),
        ),
        const SizedBox(height: 20),

        _buildSectionLabel(
          theme,
          Icons.warning_outlined,
          AppStrings.dangerZone,
          color: theme.colorScheme.error,
        ),
        const SizedBox(height: 8),
        Material(
          color: theme.colorScheme.errorContainer.withOpacity(0.3),
          borderRadius: BorderRadius.circular(20),
          clipBehavior: Clip.antiAlias,
          child: ListTile(
            leading: _iconBox(
              theme,
              Icons.delete_outline,
              theme.colorScheme.error,
              bgColor: theme.colorScheme.errorContainer.withOpacity(0.5),
            ),
            title: Text(AppStrings.resetAllData),
            subtitle: Text(AppStrings.deleteAllTransactions),
            trailing: Icon(Icons.chevron_right, color: theme.colorScheme.error),
            onTap: () => showDialog(
              context: context,
              builder: (context) => AlertDialog(
                icon: const Icon(
                  Icons.warning_rounded,
                  color: Colors.red,
                  size: 48,
                ),
                title: Text(AppStrings.resetDataQuestion),
                content: Text(AppStrings.resetWarning),
                actions: [
                  TextButton(
                    onPressed: () => Navigator.pop(context),
                    child: Text(AppStrings.cancel),
                  ),
                  FilledButton(
                    onPressed: () {
                      Navigator.pop(context);
                      widget.onReset?.call();
                    },
                    style: FilledButton.styleFrom(backgroundColor: Colors.red),
                    child: Text(AppStrings.reset),
                  ),
                ],
              ),
            ),
          ),
        ),

        const SizedBox(height: 100),
      ],
    );
  }

  Widget _buildSectionLabel(
    ThemeData theme,
    IconData icon,
    String label, {
    Color? color,
  }) {
    final c = color ?? theme.colorScheme.onSurfaceVariant;
    return Padding(
      padding: const EdgeInsetsDirectional.only(start: 4),
      child: Row(
        children: [
          Icon(icon, size: 15, color: c),
          const SizedBox(width: 6),
          Text(
            label.toUpperCase(),
            style: theme.textTheme.labelSmall?.copyWith(
              color: c,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.8,
            ),
          ),
        ],
      ),
    );
  }

  Widget _iconBox(
    ThemeData theme,
    IconData icon,
    Color iconColor, {
    Color? bgColor,
  }) {
    return Container(
      width: 40,
      height: 40,
      decoration: BoxDecoration(
        color: bgColor ?? theme.colorScheme.secondaryContainer.withOpacity(0.5),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Icon(icon, color: iconColor, size: 20),
    );
  }

  Widget _buildAppearanceSection(BuildContext context, ThemeData theme) {
    final themeManager = Provider.of<ThemeManager>(context);
    return Material(
      color: theme.colorScheme.secondaryContainer.withOpacity(0.5),
      borderRadius: BorderRadius.circular(20),
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: [
          ListTile(
            leading: _iconBox(
              theme,
              themeManager.themeMode == ThemeMode.light
                  ? Icons.light_mode
                  : themeManager.themeMode == ThemeMode.dark
                  ? Icons.dark_mode
                  : Icons.brightness_auto,
              theme.colorScheme.primary,
            ),
            title: Text(AppStrings.theme),
            subtitle: Text(_localizedThemeLabel(themeManager.themeMode)),
            trailing: Icon(
              Icons.chevron_right,
              color: theme.colorScheme.onSurfaceVariant,
            ),
            onTap: () => _showThemeModeDialog(context),
          ),
          Divider(
            height: 1,
            indent: 72,
            color: theme.colorScheme.outlineVariant.withOpacity(0.5),
          ),
          SwitchListTile(
            secondary: _iconBox(
              theme,
              Icons.colorize,
              theme.colorScheme.primary,
            ),
            title: Text(AppStrings.materialYou),
            subtitle: Text(
              themeManager.useDynamicColor
                  ? AppStrings.usingSystemColors
                  : AppStrings.usingDefaultColors,
            ),
            value: themeManager.useDynamicColor,
            onChanged: (value) {
              themeManager.setUseDynamicColor(value);
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text(
                    value
                        ? AppStrings.dynamicColorsEnabled
                        : AppStrings.dynamicColorsDisabled,
                  ),
                  duration: const Duration(seconds: 2),
                ),
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _buildLanguageSection(BuildContext context, ThemeData theme) {
    final languageManager = Provider.of<LanguageManager>(context);
    return Material(
      color: theme.colorScheme.secondaryContainer.withOpacity(0.5),
      borderRadius: BorderRadius.circular(20),
      clipBehavior: Clip.antiAlias,
      child: ListTile(
        leading: _iconBox(theme, Icons.translate, theme.colorScheme.primary),
        title: Text(AppStrings.changeLanguage),
        subtitle: Text(
          '${AppStrings.currentLanguage}: ${languageManager.getLanguageLabel()}',
        ),
        trailing: Icon(
          Icons.chevron_right,
          color: theme.colorScheme.onSurfaceVariant,
        ),
        onTap: () => _showLanguageDialog(context),
      ),
    );
  }

  void _showThemeModeDialog(BuildContext context) {
    final theme = Theme.of(context);
    final themeManager = Provider.of<ThemeManager>(context, listen: false);

    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (context) => Container(
        decoration: BoxDecoration(
          color: theme.colorScheme.surface,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
        ),
        child: SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const SizedBox(height: 16),
              _dragHandle(theme),
              Padding(
                padding: const EdgeInsets.fromLTRB(24, 0, 24, 16),
                child: Text(
                  AppStrings.chooseTheme,
                  style: theme.textTheme.headlineSmall?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              const Divider(height: 1),
              _buildThemeOption(
                context,
                theme,
                themeManager,
                ThemeMode.light,
                Icons.light_mode,
                AppStrings.light,
                AppStrings.alwaysUseLightTheme,
                Colors.amber,
              ),
              Divider(
                height: 1,
                indent: 72,
                color: theme.colorScheme.outlineVariant,
              ),
              _buildThemeOption(
                context,
                theme,
                themeManager,
                ThemeMode.dark,
                Icons.dark_mode,
                AppStrings.dark,
                AppStrings.alwaysUseDarkTheme,
                Colors.indigo,
              ),
              Divider(
                height: 1,
                indent: 72,
                color: theme.colorScheme.outlineVariant,
              ),
              _buildThemeOption(
                context,
                theme,
                themeManager,
                ThemeMode.system,
                Icons.brightness_auto,
                AppStrings.system,
                AppStrings.followSystemSettings,
                Colors.purple,
              ),
              const SizedBox(height: 16),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildThemeOption(
    BuildContext context,
    ThemeData theme,
    ThemeManager themeManager,
    ThemeMode mode,
    IconData icon,
    String title,
    String subtitle,
    Color color,
  ) {
    final isSelected = themeManager.themeMode == mode;
    return ListTile(
      leading: Container(
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(
          color: color.withOpacity(0.15),
          borderRadius: BorderRadius.circular(10),
        ),
        child: Icon(icon, color: color),
      ),
      title: Text(
        title,
        style: TextStyle(
          fontWeight: isSelected ? FontWeight.w600 : FontWeight.normal,
        ),
      ),
      subtitle: Text(subtitle),
      trailing: isSelected
          ? Icon(Icons.check_circle, color: theme.colorScheme.primary)
          : Icon(
              Icons.circle_outlined,
              color: theme.colorScheme.onSurfaceVariant.withOpacity(0.3),
            ),
      onTap: () {
        themeManager.setThemeMode(mode);
        Navigator.pop(context);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              AppStrings.format(AppStrings.themeChangedTo, [title]),
            ),
            duration: const Duration(seconds: 2),
          ),
        );
      },
    );
  }

  void _showLanguageDialog(BuildContext context) {
    final theme = Theme.of(context);
    final languageManager = Provider.of<LanguageManager>(
      context,
      listen: false,
    );

    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (context) => Container(
        decoration: BoxDecoration(
          color: theme.colorScheme.surface,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
        ),
        child: SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const SizedBox(height: 16),
              _dragHandle(theme),
              Padding(
                padding: const EdgeInsets.fromLTRB(24, 0, 24, 16),
                child: Text(
                  AppStrings.changeLanguage,
                  style: theme.textTheme.headlineSmall?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              const Divider(height: 1),
              _buildLanguageOption(
                context,
                theme,
                languageManager,
                'ar',
                AppStrings.arabic,
                'العربية',
              ),
              Divider(
                height: 1,
                indent: 24,
                color: theme.colorScheme.outlineVariant,
              ),
              _buildLanguageOption(
                context,
                theme,
                languageManager,
                'en',
                AppStrings.english,
                'English',
              ),
              const SizedBox(height: 16),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildLanguageOption(
    BuildContext context,
    ThemeData theme,
    LanguageManager languageManager,
    String code,
    String title,
    String subtitle,
  ) {
    final isSelected = languageManager.languageCode == code;
    return ListTile(
      title: Text(
        title,
        style: TextStyle(
          fontWeight: isSelected ? FontWeight.w600 : FontWeight.normal,
        ),
      ),
      subtitle: Text(subtitle),
      trailing: isSelected
          ? Icon(Icons.check_circle, color: theme.colorScheme.primary)
          : Icon(
              Icons.circle_outlined,
              color: theme.colorScheme.onSurfaceVariant.withOpacity(0.3),
            ),
      onTap: () async {
        await languageManager.setLanguage(code);
        if (context.mounted) {
          Navigator.pop(context);
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                AppStrings.format(AppStrings.languageChangedTo, [subtitle]),
              ),
              duration: const Duration(seconds: 2),
            ),
          );
        }
      },
    );
  }

  void _showCategoriesManagement(BuildContext context) {
    final theme = Theme.of(context);
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => StatefulBuilder(
        builder: (context, setModalState) => Container(
          height: MediaQuery.of(context).size.height * 0.85,
          decoration: BoxDecoration(
            color: theme.colorScheme.surface,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
          ),
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  children: [
                    _dragHandle(theme),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          AppStrings.manageCategories,
                          style: theme.textTheme.headlineSmall?.copyWith(
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        FilledButton.icon(
                          onPressed: () => _showAddEditCategory(
                            context,
                            null,
                            onSuccess: () => setModalState(() {}),
                          ),
                          icon: const Icon(Icons.add, size: 20),
                          label: Text(AppStrings.add),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const Divider(height: 1),
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.all(16),
                  children: [
                    Text(
                      AppStrings.expenseCategories,
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 8),
                    ...widget.categories!
                        .where((c) => c.isExpense && c.name != 'Transfer')
                        .map(
                          (c) => _buildCategoryTile(
                            context,
                            c,
                            onUpdate: () => setModalState(() {}),
                          ),
                        ),
                    const SizedBox(height: 20),
                    Text(
                      AppStrings.incomeCategories,
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 8),
                    ...widget.categories!
                        .where((c) => !c.isExpense && c.name != 'Transfer')
                        .map(
                          (c) => _buildCategoryTile(
                            context,
                            c,
                            onUpdate: () => setModalState(() {}),
                          ),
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

  Widget _buildCategoryTile(
    BuildContext context,
    Category category, {
    VoidCallback? onUpdate,
  }) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Material(
        color: theme.colorScheme.secondaryContainer.withOpacity(0.5),
        borderRadius: BorderRadius.circular(16),
        child: ListTile(
          leading: Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: category.color.withOpacity(0.15),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(category.icon, color: category.color, size: 20),
          ),
          title: Text(
            category.name,
            style: const TextStyle(fontWeight: FontWeight.w500),
          ),
          trailing: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              IconButton(
                icon: const Icon(Icons.edit_outlined, size: 20),
                onPressed: () => _showAddEditCategory(
                  context,
                  category,
                  onSuccess: onUpdate,
                ),
                tooltip: AppStrings.edit,
              ),
              if (category.isDeletable)
                IconButton(
                  icon: const Icon(Icons.delete_outline, size: 20),
                  color: Colors.red,
                  onPressed: () => _confirmDeleteCategory(
                    context,
                    category,
                    onSuccess: onUpdate,
                  ),
                  tooltip: AppStrings.delete,
                ),
            ],
          ),
        ),
      ),
    );
  }

  void _showAddEditCategory(
    BuildContext context,
    Category? category, {
    VoidCallback? onSuccess,
  }) {
    final theme = Theme.of(context);
    final nameController = TextEditingController(text: category?.name ?? '');
    final isEditing = category != null;
    bool isExpense = category?.isExpense ?? true;
    IconData selectedIcon = category?.icon ?? Icons.category;
    Color selectedColor = category?.color ?? Colors.blue;

    const availableIcons = [
      Icons.restaurant,
      Icons.local_cafe,
      Icons.fastfood,
      Icons.shopping_bag,
      Icons.shopping_cart,
      Icons.card_giftcard,
      Icons.directions_car,
      Icons.local_gas_station,
      Icons.flight,
      Icons.home,
      Icons.bolt,
      Icons.water_drop,
      Icons.wifi,
      Icons.phone_android,
      Icons.movie,
      Icons.sports_esports,
      Icons.sports_soccer,
      Icons.fitness_center,
      Icons.medical_services,
      Icons.medication,
      Icons.school,
      Icons.work,
      Icons.account_balance,
      Icons.savings,
      Icons.trending_up,
      Icons.pets,
      Icons.child_care,
      Icons.checkroom,
      Icons.dry_cleaning,
      Icons.build,
      Icons.computer,
      Icons.headphones,
      Icons.book,
      Icons.brush,
    ];

    const availableColors = [
      Colors.red,
      Colors.pink,
      Colors.purple,
      Colors.deepPurple,
      Colors.indigo,
      Colors.blue,
      Colors.lightBlue,
      Colors.cyan,
      Colors.teal,
      Colors.green,
      Colors.lightGreen,
      Colors.lime,
      Colors.amber,
      Colors.orange,
      Colors.deepOrange,
      Colors.brown,
    ];

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => StatefulBuilder(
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
                _dragHandle(theme),
                Text(
                  isEditing ? AppStrings.editCategory : AppStrings.addCategory,
                  style: theme.textTheme.headlineSmall?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 20),
                SegmentedButton<bool>(
                  segments: [
                    ButtonSegment(
                      value: true,
                      label: Text(AppStrings.expense),
                      icon: const Icon(Icons.remove_circle_outline),
                    ),
                    ButtonSegment(
                      value: false,
                      label: Text(AppStrings.income),
                      icon: const Icon(Icons.add_circle_outline),
                    ),
                  ],
                  selected: {isExpense},
                  onSelectionChanged: (v) =>
                      setDialogState(() => isExpense = v.first),
                ),
                const SizedBox(height: 18),
                TextField(
                  controller: nameController,
                  decoration: InputDecoration(
                    labelText: AppStrings.categoryName,
                    filled: true,
                    fillColor: theme.colorScheme.secondaryContainer.withOpacity(
                      0.5,
                    ),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide: BorderSide.none,
                    ),
                    prefixIcon: const Icon(Icons.label_outline),
                  ),
                ),
                const SizedBox(height: 18),
                Text(
                  AppStrings.icon,
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 10),
                Material(
                  color: theme.colorScheme.secondaryContainer.withOpacity(0.5),
                  borderRadius: BorderRadius.circular(16),
                  child: SizedBox(
                    height: 180,
                    child: GridView.builder(
                      padding: const EdgeInsets.all(10),
                      gridDelegate:
                          const SliverGridDelegateWithFixedCrossAxisCount(
                            crossAxisCount: 6,
                            crossAxisSpacing: 8,
                            mainAxisSpacing: 8,
                          ),
                      itemCount: availableIcons.length,
                      itemBuilder: (context, index) {
                        final icon = availableIcons[index];
                        final isSelected = icon == selectedIcon;
                        return InkWell(
                          onTap: () =>
                              setDialogState(() => selectedIcon = icon),
                          borderRadius: BorderRadius.circular(10),
                          child: Container(
                            decoration: BoxDecoration(
                              color: isSelected
                                  ? selectedColor.withOpacity(0.15)
                                  : Colors.transparent,
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Icon(
                              icon,
                              color: isSelected
                                  ? selectedColor
                                  : theme.colorScheme.onSurfaceVariant,
                              size: 22,
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                ),
                const SizedBox(height: 18),
                Text(
                  AppStrings.color,
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 10,
                  runSpacing: 10,
                  children: availableColors.map((color) {
                    final isSelected = color == selectedColor;
                    return InkWell(
                      onTap: () => setDialogState(() => selectedColor = color),
                      borderRadius: BorderRadius.circular(24),
                      child: Container(
                        width: 40,
                        height: 40,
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
                            ? const Icon(
                                Icons.check,
                                color: Colors.white,
                                size: 20,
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
                          if (nameController.text.trim().isEmpty) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text(
                                  AppStrings.pleaseEnterCategoryName,
                                ),
                                backgroundColor: Colors.red,
                              ),
                            );
                            return;
                          }
                          final newCategory = Category(
                            id:
                                category?.id ??
                                DateTime.now().millisecondsSinceEpoch
                                    .toString(),
                            name: nameController.text.trim(),
                            icon: selectedIcon,
                            color: selectedColor,
                            isExpense: isExpense,
                          );
                          if (isEditing) {
                            widget.onUpdateCategory?.call(newCategory);
                          } else {
                            widget.onAddCategory?.call(newCategory);
                          }
                          Navigator.pop(context);
                          onSuccess?.call();
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text(
                                isEditing
                                    ? AppStrings.categoryUpdatedSuccess
                                    : AppStrings.categoryAddedSuccess,
                              ),
                              backgroundColor: Colors.green,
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
                          isEditing ? AppStrings.update : AppStrings.add,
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

  void _confirmDeleteCategory(
    BuildContext context,
    Category category, {
    VoidCallback? onSuccess,
  }) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        icon: const Icon(Icons.warning_rounded, color: Colors.orange, size: 48),
        title: Text(AppStrings.deleteCategory),
        content: Text(
          AppStrings.format(AppStrings.deleteCategoryConfirm, [category.name]),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(AppStrings.cancel),
          ),
          FilledButton(
            onPressed: () {
              widget.onDeleteCategory?.call(category.id);
              Navigator.pop(context);
              onSuccess?.call();
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text(AppStrings.categoryDeleted),
                  duration: const Duration(seconds: 2),
                ),
              );
            },
            style: FilledButton.styleFrom(backgroundColor: Colors.red),
            child: Text(AppStrings.delete),
          ),
        ],
      ),
    );
  }

  Widget _dragHandle(ThemeData theme) {
    return Center(
      child: Container(
        width: 32,
        height: 4,
        margin: const EdgeInsets.only(bottom: 20),
        decoration: BoxDecoration(
          color: theme.colorScheme.onSurfaceVariant.withOpacity(0.4),
          borderRadius: BorderRadius.circular(2),
        ),
      ),
    );
  }

  void _showExportOptionsSheet(BuildContext context) {
    if (widget.onExportData == null) {
      _showErrorSnackBar(context, AppStrings.exportFunctionNotAvailable);
      return;
    }

    final theme = Theme.of(context);
    final isAr = Localizations.maybeLocaleOf(context)?.languageCode == 'ar';
    bool isWorking = false;

    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (sheetCtx) => StatefulBuilder(
        builder: (context, setModalState) => Container(
          decoration: BoxDecoration(
            color: theme.colorScheme.surface,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
          ),
          child: SafeArea(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _dragHandle(theme),
                  Row(
                    children: [
                      Container(
                        width: 44,
                        height: 44,
                        decoration: BoxDecoration(
                          color: Colors.green.withOpacity(0.12),
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: const Icon(
                          Icons.backup_outlined,
                          color: Colors.green,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              AppStrings.exportData,
                              style: theme.textTheme.titleLarge?.copyWith(
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            Text(
                              AppStrings.saveDataBackup,
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: theme.colorScheme.onSurfaceVariant,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 24),
                  if (isWorking)
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 16),
                      child: Center(child: CircularProgressIndicator()),
                    )
                  else
                    Row(
                      children: [
                        Expanded(
                          child: FilledButton.icon(
                            onPressed: () async {
                              setModalState(() => isWorking = true);
                              await _exportToDevice(sheetCtx, isAr);
                            },
                            icon: const Icon(Icons.save_alt_rounded),
                            label: Text(isAr ? 'حفظ على الجهاز' : 'Save File'),
                            style: FilledButton.styleFrom(
                              padding: const EdgeInsets.symmetric(vertical: 14),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(14),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: () async {
                              setModalState(() => isWorking = true);
                              await _shareBackupFile(sheetCtx);
                            },
                            icon: const Icon(Icons.share_rounded),
                            label: Text(isAr ? 'مشاركة' : 'Share'),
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
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _exportToDevice(BuildContext sheetCtx, bool isAr) async {
    try {
      final jsonData = await widget.onExportData!();
      final bytes = Uint8List.fromList(utf8.encode(jsonData));
      final timestamp = DateTime.now()
          .toIso8601String()
          .split('.')[0]
          .replaceAll(':', '-');
      final fileName = 'nabih_wallet_backup_$timestamp.json';

      final outputPath = await FilePicker.platform.saveFile(
        dialogTitle: isAr ? 'حفظ النسخة الاحتياطية' : 'Save Backup File',
        fileName: fileName,
        type: FileType.custom,
        allowedExtensions: ['json'],
        bytes: bytes,
      );

      if (sheetCtx.mounted) Navigator.pop(sheetCtx);

      if (outputPath != null) {
        if (!Platform.isAndroid && !Platform.isIOS) {
          final file = File(outputPath);
          if (!await file.exists() || await file.length() == 0) {
            await file.writeAsBytes(bytes, flush: true);
          }
        }
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(AppStrings.dataExportedSuccess),
              backgroundColor: Colors.green,
              duration: const Duration(seconds: 2),
            ),
          );
        }
      }
    } catch (e) {
      if (sheetCtx.mounted) Navigator.pop(sheetCtx);
      if (mounted) {
        _showErrorSnackBar(
          context,
          AppStrings.format(AppStrings.exportFailed, [e.toString()]),
        );
      }
    }
  }

  Future<void> _shareBackupFile(BuildContext sheetCtx) async {
    try {
      final jsonData = await widget.onExportData!();
      final directory = await getTemporaryDirectory();
      final timestamp = DateTime.now()
          .toIso8601String()
          .split('.')[0]
          .replaceAll(':', '-');
      final file = File(
        '${directory.path}/nabih_wallet_backup_$timestamp.json',
      );
      await file.writeAsString(jsonData);
      if (sheetCtx.mounted) Navigator.pop(sheetCtx);
      await Share.shareXFiles(
        [XFile(file.path)],
        subject: 'Nabih Wallet Backup',
        text: 'Nabih Wallet financial data backup',
      );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(AppStrings.dataExportedSuccess),
            duration: const Duration(seconds: 2),
          ),
        );
      }
    } catch (e) {
      if (sheetCtx.mounted) Navigator.pop(sheetCtx);
      if (mounted) {
        _showErrorSnackBar(
          context,
          AppStrings.format(AppStrings.exportFailed, [e.toString()]),
        );
      }
    }
  }

  Future<void> _handleImport(BuildContext context) async {
    bool dialogOpen = false;
    try {
      final result = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['json'],
      );
      if (result == null || result.files.single.path == null) return;
      final file = File(result.files.single.path!);
      final jsonString = await file.readAsString();
      try {
        json.decode(jsonString);
      } catch (_) {
        if (context.mounted) {
          _showErrorSnackBar(context, AppStrings.invalidBackupFile);
        }
        return;
      }
      if (context.mounted) {
        final confirmed = await showDialog<bool>(
          context: context,
          builder: (context) => AlertDialog(
            icon: const Icon(
              Icons.warning_rounded,
              color: Colors.orange,
              size: 48,
            ),
            title: Text(AppStrings.importDataQuestion),
            content: Text(AppStrings.importWarning),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: Text(AppStrings.cancel),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(context, true),
                child: Text(AppStrings.import),
              ),
            ],
          ),
        );
        if (confirmed == true && context.mounted) {
          dialogOpen = true;
          showDialog(
            context: context,
            barrierDismissible: false,
            builder: (context) =>
                const Center(child: CircularProgressIndicator()),
          );
          if (widget.onImportData != null) {
            await widget.onImportData!(jsonString);
          }
          if (context.mounted && dialogOpen) {
            Navigator.pop(context);
            dialogOpen = false;
          }
          if (context.mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text(AppStrings.dataImportedSuccess),
                duration: const Duration(seconds: 2),
              ),
            );
          }
        }
      }
    } catch (e) {
      if (context.mounted) {
        if (dialogOpen) Navigator.of(context).pop();
        _showErrorSnackBar(
          context,
          AppStrings.format(AppStrings.importFailed, [e.toString()]),
        );
      }
    }
  }

  void _showErrorSnackBar(BuildContext context, String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: Colors.red,
        duration: const Duration(seconds: 3),
      ),
    );
  }
}
