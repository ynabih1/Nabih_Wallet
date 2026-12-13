import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart' hide Category;
import 'package:flutter/material.dart';
import 'package:local_auth/local_auth.dart';
import 'package:material_symbols_icons/symbols.dart';
// ignore: depend_on_referenced_packages
import 'package:path_provider/path_provider.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:wallet/constants/app_strings.dart';
import 'package:wallet/manager/language_manager.dart';
import 'package:wallet/manager/theme_manager.dart';
import 'package:wallet/model.dart';
import 'package:wallet/theme/app_theme.dart';
import 'package:wallet/widgets/app_switch.dart';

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

  IconData _chevronIcon(BuildContext context) {
    return Directionality.of(context) == TextDirection.rtl
        ? Symbols.chevron_left_rounded
        : Symbols.chevron_right_rounded;
  }

  List<Category> get _visibleCategories {
    if (widget.categories == null) return const [];
    return widget.categories!
        .where((c) => c.name.trim().toLowerCase() != 'transfer')
        .toList();
  }

  @override
  Widget build(BuildContext context) {
    AppStrings.init(context);
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final appColors = AppColors.of(context);
    final bottomClearance = 176.0 + MediaQuery.of(context).padding.bottom;

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
      children: [
        if (_biometricAvailable) ...[
          _buildSectionLabel(
            theme,
            Symbols.security_rounded,
            AppStrings.security,
          ),
          const SizedBox(height: 8),
          Material(
            color: colorScheme.secondaryContainer,
            borderRadius: BorderRadius.circular(20),
            clipBehavior: Clip.antiAlias,
            child: ListTile(
              onTap: widget.onBiometricChanged != null
                  ? () => _toggleBiometric(!(widget.biometricEnabled ?? false))
                  : null,
              leading: _iconBox(
                theme,
                Symbols.fingerprint_rounded,
                colorScheme.primary,
              ),
              title: Text(
                '$_biometricType ${AppStrings.biometricLock}',
                style: AppTypography.cardTitle(colorScheme.onSurface),
              ),
              subtitle: Text(
                (widget.biometricEnabled ?? false)
                    ? '${AppStrings.appIsLockedWith} $_biometricType'
                    : AppStrings.format(AppStrings.requireToOpenApp, [
                        _biometricType,
                      ]),
                style: AppTypography.secondary(
                  colorScheme.onSurfaceVariant,
                  fontSize: 12,
                ),
              ),
              trailing: AppSwitch(
                value: widget.biometricEnabled ?? false,
                onChanged:
                    widget.onBiometricChanged != null ? _toggleBiometric : null,
              ),
            ),
          ),
          const SizedBox(height: 18),
        ],
        _buildSectionLabel(
          theme,
          Symbols.palette_rounded,
          AppStrings.appearance,
        ),
        const SizedBox(height: 8),
        _buildAppearanceSection(context, theme),
        const SizedBox(height: 18),
        _buildSectionLabel(
          theme,
          Symbols.language_rounded,
          AppStrings.language,
        ),
        const SizedBox(height: 8),
        _buildLanguageSection(context, theme),
        const SizedBox(height: 18),
        if (widget.categories != null) ...[
          _buildSectionLabel(
            theme,
            Symbols.category_rounded,
            AppStrings.categories,
          ),
          const SizedBox(height: 8),
          Material(
            color: colorScheme.secondaryContainer,
            borderRadius: BorderRadius.circular(20),
            clipBehavior: Clip.antiAlias,
            child: ListTile(
              leading: _iconBox(
                theme,
                Symbols.edit_rounded,
                colorScheme.primary,
              ),
              title: Text(
                AppStrings.manageCategories,
                style: AppTypography.cardTitle(colorScheme.onSurface),
              ),
              subtitle: Text(
                AppStrings.format(AppStrings.categoriesCount, [
                  _visibleCategories.length.toString(),
                ]),
                style: AppTypography.numeric(
                  fontSize: 12,
                  fontWeight: FontWeight.w500,
                  color: colorScheme.onSurfaceVariant,
                ),
              ),
              trailing: Icon(
                _chevronIcon(context),
                color: colorScheme.onSurfaceVariant,
              ),
              onTap: () => _showCategoriesManagement(context),
            ),
          ),
          const SizedBox(height: 18),
        ],
        _buildSectionLabel(
          theme,
          Symbols.cloud_rounded,
          AppStrings.dataManagement,
        ),
        const SizedBox(height: 8),
        Material(
          color: colorScheme.secondaryContainer,
          borderRadius: BorderRadius.circular(20),
          clipBehavior: Clip.antiAlias,
          child: Column(
            children: [
              ListTile(
                leading: _iconBox(
                  theme,
                  Symbols.upload_file_rounded,
                  appColors.exportAccent,
                  bgColor: appColors.exportAccent.withAlpha(0x24),
                ),
                title: Text(
                  AppStrings.exportData,
                  style: AppTypography.cardTitle(colorScheme.onSurface),
                ),
                subtitle: Text(
                  AppStrings.saveDataBackup,
                  style: AppTypography.secondary(
                    colorScheme.onSurfaceVariant,
                    fontSize: 12,
                  ),
                ),
                trailing: Icon(
                  _chevronIcon(context),
                  color: colorScheme.onSurfaceVariant,
                ),
                onTap: () => _showExportOptionsSheet(context),
              ),
              Divider(
                height: 1,
                indent: 72,
                color: colorScheme.outlineVariant.withOpacity(0.45),
              ),
              ListTile(
                leading: _iconBox(
                  theme,
                  Symbols.download_rounded,
                  appColors.importAccent,
                  bgColor: appColors.importAccent.withAlpha(0x24),
                ),
                title: Text(
                  AppStrings.importData,
                  style: AppTypography.cardTitle(colorScheme.onSurface),
                ),
                subtitle: Text(
                  AppStrings.restoreFromBackup,
                  style: AppTypography.secondary(
                    colorScheme.onSurfaceVariant,
                    fontSize: 12,
                  ),
                ),
                trailing: Icon(
                  _chevronIcon(context),
                  color: colorScheme.onSurfaceVariant,
                ),
                onTap: () => _handleImport(context),
              ),
            ],
          ),
        ),
        const SizedBox(height: 18),
        _buildSectionLabel(
          theme,
          Symbols.warning_rounded,
          AppStrings.dangerZone,
          color: colorScheme.error,
        ),
        const SizedBox(height: 8),
        Material(
          color: colorScheme.errorContainer.withOpacity(0.35),
          borderRadius: BorderRadius.circular(20),
          clipBehavior: Clip.antiAlias,
          child: ListTile(
            leading: _iconBox(
              theme,
              Symbols.delete_rounded,
              colorScheme.error,
              bgColor: colorScheme.errorContainer.withOpacity(0.6),
            ),
            title: Text(
              AppStrings.resetAllData,
              style: AppTypography.cardTitle(colorScheme.onSurface),
            ),
            subtitle: Text(
              AppStrings.deleteAllTransactions,
              style: AppTypography.secondary(
                colorScheme.onSurfaceVariant,
                fontSize: 12,
              ),
            ),
            trailing: Icon(_chevronIcon(context), color: colorScheme.error),
            onTap: () => showDialog(
              context: context,
              builder: (dialogCtx) => AlertDialog(
                icon: Icon(
                  Symbols.warning_rounded,
                  color: colorScheme.error,
                  size: 44,
                ),
                title: Text(AppStrings.resetDataQuestion),
                content: Text(AppStrings.resetWarning),
                actions: [
                  TextButton(
                    onPressed: () => Navigator.pop(dialogCtx),
                    child: Text(AppStrings.cancel),
                  ),
                  FilledButton(
                    onPressed: () {
                      Navigator.pop(dialogCtx);
                      widget.onReset?.call();
                    },
                    style: FilledButton.styleFrom(
                      backgroundColor: colorScheme.error,
                      foregroundColor: colorScheme.onError,
                    ),
                    child: Text(AppStrings.reset),
                  ),
                ],
              ),
            ),
          ),
        ),
        SizedBox(height: bottomClearance),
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
            style: TextStyle(
              fontFamily: AppTypography.textFamily,
              fontSize: 11,
              color: c,
              fontWeight: FontWeight.w800,
              letterSpacing: 0.7,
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
        color: bgColor ?? theme.colorScheme.secondaryContainer,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Icon(icon, color: iconColor, size: 20),
    );
  }

  Widget _buildAppearanceSection(BuildContext context, ThemeData theme) {
    final colorScheme = theme.colorScheme;
    final themeManager = Provider.of<ThemeManager>(context);

    void onDynamicToggle(bool value) {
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
    }

    return Material(
      color: colorScheme.secondaryContainer,
      borderRadius: BorderRadius.circular(20),
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: [
          ListTile(
            leading: _iconBox(
              theme,
              themeManager.themeMode == ThemeMode.light
                  ? Symbols.light_mode_rounded
                  : themeManager.themeMode == ThemeMode.dark
                      ? Symbols.dark_mode_rounded
                      : Symbols.brightness_auto_rounded,
              colorScheme.primary,
            ),
            title: Text(
              AppStrings.theme,
              style: AppTypography.cardTitle(colorScheme.onSurface),
            ),
            subtitle: Text(
              _localizedThemeLabel(themeManager.themeMode),
              style: AppTypography.secondary(
                colorScheme.onSurfaceVariant,
                fontSize: 12,
              ),
            ),
            trailing: Icon(
              _chevronIcon(context),
              color: colorScheme.onSurfaceVariant,
            ),
            onTap: () => _showThemeModeDialog(context),
          ),
          Divider(
            height: 1,
            indent: 72,
            color: colorScheme.outlineVariant.withOpacity(0.45),
          ),
          ListTile(
            onTap: () => onDynamicToggle(!themeManager.useDynamicColor),
            leading: _iconBox(
              theme,
              Symbols.colorize_rounded,
              colorScheme.primary,
            ),
            title: Text(
              AppStrings.materialYou,
              style: AppTypography.cardTitle(colorScheme.onSurface),
            ),
            subtitle: Text(
              themeManager.useDynamicColor
                  ? AppStrings.usingSystemColors
                  : AppStrings.usingDefaultColors,
              style: AppTypography.secondary(
                colorScheme.onSurfaceVariant,
                fontSize: 12,
              ),
            ),
            trailing: AppSwitch(
              value: themeManager.useDynamicColor,
              onChanged: onDynamicToggle,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildLanguageSection(BuildContext context, ThemeData theme) {
    final colorScheme = theme.colorScheme;
    final languageManager = Provider.of<LanguageManager>(context);
    return Material(
      color: colorScheme.secondaryContainer,
      borderRadius: BorderRadius.circular(20),
      clipBehavior: Clip.antiAlias,
      child: ListTile(
        leading: _iconBox(
          theme,
          Symbols.translate_rounded,
          colorScheme.primary,
        ),
        title: Text(
          AppStrings.changeLanguage,
          style: AppTypography.cardTitle(colorScheme.onSurface),
        ),
        subtitle: Text(
          '${AppStrings.currentLanguage}: ${languageManager.getLanguageLabel()}',
          style: AppTypography.secondary(
            colorScheme.onSurfaceVariant,
            fontSize: 12,
          ),
        ),
        trailing: Icon(
          _chevronIcon(context),
          color: colorScheme.onSurfaceVariant,
        ),
        onTap: () => _showLanguageDialog(context),
      ),
    );
  }

  void _showThemeModeDialog(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final appColors = AppColors.of(context);
    final themeManager = Provider.of<ThemeManager>(context, listen: false);

    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (sheetCtx) => Container(
        decoration: BoxDecoration(
          color: colorScheme.surface,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
        ),
        child: SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const SizedBox(height: 16),
              _dragHandle(theme),
              Padding(
                padding: const EdgeInsets.fromLTRB(22, 0, 22, 16),
                child: Text(
                  AppStrings.chooseTheme,
                  style: theme.textTheme.titleLarge?.copyWith(
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              Divider(
                height: 1,
                color: colorScheme.outlineVariant.withOpacity(0.4),
              ),
              _buildThemeOption(
                sheetCtx,
                theme,
                themeManager,
                ThemeMode.light,
                Symbols.light_mode_rounded,
                AppStrings.light,
                AppStrings.alwaysUseLightTheme,
                appColors.themeLightAccent,
              ),
              Divider(
                height: 1,
                indent: 72,
                color: colorScheme.outlineVariant.withOpacity(0.4),
              ),
              _buildThemeOption(
                sheetCtx,
                theme,
                themeManager,
                ThemeMode.dark,
                Symbols.dark_mode_rounded,
                AppStrings.dark,
                AppStrings.alwaysUseDarkTheme,
                appColors.themeDarkAccent,
              ),
              Divider(
                height: 1,
                indent: 72,
                color: colorScheme.outlineVariant.withOpacity(0.4),
              ),
              _buildThemeOption(
                sheetCtx,
                theme,
                themeManager,
                ThemeMode.system,
                Symbols.brightness_auto_rounded,
                AppStrings.system,
                AppStrings.followSystemSettings,
                appColors.themeSystemAccent,
              ),
              const SizedBox(height: 16),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildThemeOption(
    BuildContext sheetCtx,
    ThemeData theme,
    ThemeManager themeManager,
    ThemeMode mode,
    IconData icon,
    String title,
    String subtitle,
    Color color,
  ) {
    final colorScheme = theme.colorScheme;
    final isSelected = themeManager.themeMode == mode;
    return ListTile(
      leading: Container(
        width: 40,
        height: 40,
        decoration: BoxDecoration(
          color: color.withAlpha(0x24),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Icon(icon, color: color, size: 20),
      ),
      title: Text(
        title,
        style: TextStyle(
          fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
        ),
      ),
      subtitle: Text(subtitle),
      trailing: isSelected
          ? Icon(
              Symbols.check_circle_rounded,
              fill: 1,
              weight: 500,
              color: colorScheme.primary,
            )
          : Icon(
              Symbols.radio_button_unchecked_rounded,
              color: colorScheme.onSurfaceVariant.withOpacity(0.35),
            ),
      onTap: () {
        themeManager.setThemeMode(mode);
        Navigator.pop(sheetCtx);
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
    final colorScheme = theme.colorScheme;
    final languageManager = Provider.of<LanguageManager>(
      context,
      listen: false,
    );

    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (sheetCtx) => Container(
        decoration: BoxDecoration(
          color: colorScheme.surface,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
        ),
        child: SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const SizedBox(height: 16),
              _dragHandle(theme),
              Padding(
                padding: const EdgeInsets.fromLTRB(22, 0, 22, 16),
                child: Text(
                  AppStrings.changeLanguage,
                  style: theme.textTheme.titleLarge?.copyWith(
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              Divider(
                height: 1,
                color: colorScheme.outlineVariant.withOpacity(0.4),
              ),
              _buildLanguageOption(
                sheetCtx,
                theme,
                languageManager,
                'ar',
                AppStrings.arabic,
                'العربية',
              ),
              Divider(
                height: 1,
                indent: 22,
                color: colorScheme.outlineVariant.withOpacity(0.4),
              ),
              _buildLanguageOption(
                sheetCtx,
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
    BuildContext sheetCtx,
    ThemeData theme,
    LanguageManager languageManager,
    String code,
    String title,
    String subtitle,
  ) {
    final colorScheme = theme.colorScheme;
    final isSelected = languageManager.languageCode == code;
    return ListTile(
      title: Text(
        title,
        style: TextStyle(
          fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
        ),
      ),
      subtitle: Text(subtitle),
      trailing: isSelected
          ? Icon(
              Symbols.check_circle_rounded,
              fill: 1,
              weight: 500,
              color: colorScheme.primary,
            )
          : Icon(
              Symbols.radio_button_unchecked_rounded,
              color: colorScheme.onSurfaceVariant.withOpacity(0.35),
            ),
      onTap: () async {
        await languageManager.setLanguage(code);
        if (sheetCtx.mounted) Navigator.pop(sheetCtx);
        if (mounted) {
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
    final colorScheme = theme.colorScheme;
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheetCtx) => StatefulBuilder(
        builder: (context, setModalState) {
          final visible = _visibleCategories;
          return Container(
            height: MediaQuery.of(context).size.height * 0.85,
            decoration: BoxDecoration(
              color: colorScheme.surface,
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(28),
              ),
            ),
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(22, 16, 22, 18),
                  child: Column(
                    children: [
                      _dragHandle(theme),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            AppStrings.manageCategories,
                            style: theme.textTheme.titleLarge?.copyWith(
                              fontSize: 20,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          FilledButton.icon(
                            onPressed: () => _showAddEditCategory(
                              context,
                              null,
                              onSuccess: () => setModalState(() {}),
                            ),
                            icon: const Icon(Symbols.add_rounded, size: 18),
                            label: Text(AppStrings.add),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                Divider(
                  height: 1,
                  color: colorScheme.outlineVariant.withOpacity(0.4),
                ),
                Expanded(
                  child: ListView(
                    padding: const EdgeInsets.all(16),
                    children: [
                      Text(
                        AppStrings.expenseCategories,
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: colorScheme.onSurfaceVariant,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 8),
                      ...visible.where((c) => c.isExpense).map(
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
                          color: colorScheme.onSurfaceVariant,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 8),
                      ...visible.where((c) => !c.isExpense).map(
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
          );
        },
      ),
    );
  }

  Widget _buildCategoryTile(
    BuildContext context,
    Category category, {
    VoidCallback? onUpdate,
  }) {
    final colorScheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Material(
        color: colorScheme.secondaryContainer,
        borderRadius: BorderRadius.circular(18),
        child: ListTile(
          leading: Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: category.color.withAlpha(0x24),
              borderRadius: BorderRadius.circular(13),
            ),
            child: Icon(category.icon, color: category.color, size: 21),
          ),
          title: Text(
            category.name,
            style: AppTypography.cardTitle(colorScheme.onSurface),
          ),
          trailing: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              IconButton(
                icon: const Icon(Symbols.edit_rounded, size: 20),
                onPressed: () => _showAddEditCategory(
                  context,
                  category,
                  onSuccess: onUpdate,
                ),
                tooltip: AppStrings.edit,
              ),
              if (category.isDeletable)
                IconButton(
                  icon: const Icon(Symbols.delete_rounded, size: 20),
                  color: colorScheme.error,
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
    final colorScheme = theme.colorScheme;
    final appColors = AppColors.of(context);
    final nameController = TextEditingController(text: category?.name ?? '');
    final isEditing = category != null;
    bool isExpense = category?.isExpense ?? true;
    IconData selectedIcon = category?.icon ?? Symbols.category_rounded;
    Color selectedColor = category?.color ?? AppTheme.categoryBlue;

    const availableIcons = [
      Symbols.restaurant_rounded,
      Symbols.local_cafe_rounded,
      Symbols.fastfood_rounded,
      Symbols.shopping_bag_rounded,
      Symbols.shopping_cart_rounded,
      Symbols.card_giftcard_rounded,
      Symbols.directions_car_rounded,
      Symbols.local_gas_station_rounded,
      Symbols.flight_rounded,
      Symbols.home_rounded,
      Symbols.bolt_rounded,
      Symbols.water_drop_rounded,
      Symbols.wifi_rounded,
      Symbols.phone_android_rounded,
      Symbols.movie_rounded,
      Symbols.sports_esports_rounded,
      Symbols.sports_soccer_rounded,
      Symbols.fitness_center_rounded,
      Symbols.medical_services_rounded,
      Symbols.medication_rounded,
      Symbols.school_rounded,
      Symbols.work_rounded,
      Symbols.account_balance_rounded,
      Symbols.savings_rounded,
      Symbols.trending_up_rounded,
      Symbols.pets_rounded,
      Symbols.child_care_rounded,
      Symbols.checkroom_rounded,
      Symbols.dry_cleaning_rounded,
      Symbols.build_rounded,
      Symbols.computer_rounded,
      Symbols.headphones_rounded,
      Symbols.book_rounded,
      Symbols.brush_rounded,
    ];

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
                _dragHandle(theme),
                Text(
                  isEditing ? AppStrings.editCategory : AppStrings.addCategory,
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
                        value: true,
                        label: Text(AppStrings.expense),
                        icon: const Icon(
                          Symbols.do_not_disturb_on_rounded,
                          size: 16,
                        ),
                      ),
                      ButtonSegment(
                        value: false,
                        label: Text(AppStrings.income),
                        icon: const Icon(Symbols.add_circle_rounded, size: 16),
                      ),
                    ],
                    selected: {isExpense},
                    onSelectionChanged: (v) =>
                        setDialogState(() => isExpense = v.first),
                  ),
                ),
                const SizedBox(height: 18),
                TextField(
                  controller: nameController,
                  decoration: InputDecoration(
                    labelText: AppStrings.categoryName,
                    filled: true,
                    fillColor: colorScheme.secondaryContainer,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide: BorderSide.none,
                    ),
                    prefixIcon: const Icon(Symbols.label_rounded, size: 20),
                  ),
                ),
                const SizedBox(height: 18),
                Text(
                  AppStrings.icon,
                  style: theme.textTheme.labelMedium?.copyWith(
                    fontWeight: FontWeight.w800,
                    color: colorScheme.onSurface,
                  ),
                ),
                const SizedBox(height: 10),
                Material(
                  color: colorScheme.secondaryContainer,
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
                                  ? selectedColor.withAlpha(0x24)
                                  : Colors.transparent,
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Icon(
                              icon,
                              color: isSelected
                                  ? selectedColor
                                  : colorScheme.onSurfaceVariant,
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
                  style: theme.textTheme.labelMedium?.copyWith(
                    fontWeight: FontWeight.w800,
                    color: colorScheme.onSurface,
                  ),
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 10,
                  runSpacing: 10,
                  children: AppTheme.categoryPalette.map((color) {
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
                                ? colorScheme.onSurface
                                : Colors.transparent,
                            width: 3,
                          ),
                        ),
                        child: isSelected
                            ? Icon(
                                Symbols.check_rounded,
                                color: appColors.onColorSwatch,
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
                          if (nameController.text.trim().isEmpty) {
                            ScaffoldMessenger.of(this.context).showSnackBar(
                              SnackBar(
                                content: Text(
                                  AppStrings.pleaseEnterCategoryName,
                                ),
                              ),
                            );
                            return;
                          }
                          final newCategory = Category(
                            id: category?.id ??
                                DateTime.now()
                                    .millisecondsSinceEpoch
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
                          Navigator.pop(sheetCtx);
                          onSuccess?.call();
                          ScaffoldMessenger.of(this.context).showSnackBar(
                            SnackBar(
                              content: Text(
                                isEditing
                                    ? AppStrings.categoryUpdatedSuccess
                                    : AppStrings.categoryAddedSuccess,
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
    final colorScheme = Theme.of(context).colorScheme;
    final appColors = AppColors.of(context);
    showDialog(
      context: context,
      builder: (dialogCtx) => AlertDialog(
        icon: Icon(
          Symbols.warning_rounded,
          color: appColors.warningAccent,
          size: 44,
        ),
        title: Text(AppStrings.deleteCategory),
        content: Text(
          AppStrings.format(AppStrings.deleteCategoryConfirm, [category.name]),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogCtx),
            child: Text(AppStrings.cancel),
          ),
          FilledButton(
            onPressed: () {
              widget.onDeleteCategory?.call(category.id);
              Navigator.pop(dialogCtx);
              onSuccess?.call();
              ScaffoldMessenger.of(this.context).showSnackBar(
                SnackBar(
                  content: Text(AppStrings.categoryDeleted),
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

  Widget _dragHandle(ThemeData theme) {
    return Center(
      child: Container(
        width: 34,
        height: 4,
        margin: const EdgeInsets.only(bottom: 18),
        decoration: BoxDecoration(
          color: theme.colorScheme.onSurfaceVariant.withOpacity(0.35),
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
    final colorScheme = theme.colorScheme;
    final appColors = AppColors.of(context);
    bool isWorking = false;

    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (sheetCtx) => StatefulBuilder(
        builder: (context, setModalState) => Container(
          decoration: BoxDecoration(
            color: colorScheme.surface,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
          ),
          child: SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(22, 16, 22, 28),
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
                          color: appColors.exportAccent.withAlpha(0x24),
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: Icon(
                          Symbols.backup_rounded,
                          color: appColors.exportAccent,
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
                                fontSize: 18,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            Text(
                              AppStrings.saveDataBackup,
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: colorScheme.onSurfaceVariant,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 22),
                  if (isWorking)
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 16),
                      child: Center(child: CircularProgressIndicator()),
                    )
                  else
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: () async {
                              setModalState(() => isWorking = true);
                              await _exportToDevice(sheetCtx);
                            },
                            icon: const Icon(
                              Symbols.download_rounded,
                              size: 18,
                            ),
                            label: Text(AppStrings.saveToDevice),
                            style: OutlinedButton.styleFrom(
                              padding: const EdgeInsets.symmetric(vertical: 14),
                              side: BorderSide(color: colorScheme.outline),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(14),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: FilledButton.icon(
                            onPressed: () async {
                              setModalState(() => isWorking = true);
                              await _shareBackupFile(sheetCtx);
                            },
                            icon: const Icon(Symbols.share_rounded, size: 18),
                            label: Text(AppStrings.share),
                            style: FilledButton.styleFrom(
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

  Future<void> _exportToDevice(BuildContext sheetCtx) async {
    try {
      final jsonData = await widget.onExportData!();
      final bytes = Uint8List.fromList(utf8.encode(jsonData));
      final timestamp = DateTime.now()
          .toIso8601String()
          .split('.')[0]
          .replaceAll(':', '-');
      final fileName = 'nabih_wallet_backup_$timestamp.json';

      final outputPath = await FilePicker.platform.saveFile(
        dialogTitle: AppStrings.exportData,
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
          if (!await file.exists() || await file.length() == 0) {
            throw Exception('Backup file could not be verified on disk');
          }
        }
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(AppStrings.dataExportedSuccess),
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
    final appColors = AppColors.of(context);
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
          builder: (dialogCtx) => AlertDialog(
            icon: Icon(
              Symbols.warning_rounded,
              color: appColors.warningAccent,
              size: 44,
            ),
            title: Text(AppStrings.importDataQuestion),
            content: Text(AppStrings.importWarning),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialogCtx, false),
                child: Text(AppStrings.cancel),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(dialogCtx, true),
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
            builder: (_) => const Center(child: CircularProgressIndicator()),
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
        duration: const Duration(seconds: 3),
      ),
    );
  }
}
