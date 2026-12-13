import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

@immutable
class AppColors extends ThemeExtension<AppColors> {
  final Color income;
  final Color expense;
  final Color debtProgress;
  final Color secondaryContainerSolid;
  final Color navBarBackground;
  final Color navBarBorder;
  final Color navBarShadow;
  final Color dailyCardBackground;
  final Color dailyCardOverBackground;
  final Color headerCollapsedBorder;
  final Color snackbarBackground;
  final Color snackbarForeground;
  final Color exportAccent;
  final Color importAccent;
  final Color warningAccent;
  final Color themeLightAccent;
  final Color themeDarkAccent;
  final Color themeSystemAccent;
  final Color onColorSwatch;

  const AppColors({
    required this.income,
    required this.expense,
    required this.debtProgress,
    required this.secondaryContainerSolid,
    required this.navBarBackground,
    required this.navBarBorder,
    required this.navBarShadow,
    required this.dailyCardBackground,
    required this.dailyCardOverBackground,
    required this.headerCollapsedBorder,
    required this.snackbarBackground,
    required this.snackbarForeground,
    required this.exportAccent,
    required this.importAccent,
    required this.warningAccent,
    required this.themeLightAccent,
    required this.themeDarkAccent,
    required this.themeSystemAccent,
    required this.onColorSwatch,
  });

  static AppColors of(BuildContext context) {
    final ext = Theme.of(context).extension<AppColors>();
    if (ext != null) return ext;
    return Theme.of(context).brightness == Brightness.dark
        ? AppTheme.darkColors
        : AppTheme.lightColors;
  }

  @override
  AppColors copyWith({
    Color? income,
    Color? expense,
    Color? debtProgress,
    Color? secondaryContainerSolid,
    Color? navBarBackground,
    Color? navBarBorder,
    Color? navBarShadow,
    Color? dailyCardBackground,
    Color? dailyCardOverBackground,
    Color? headerCollapsedBorder,
    Color? snackbarBackground,
    Color? snackbarForeground,
    Color? exportAccent,
    Color? importAccent,
    Color? warningAccent,
    Color? themeLightAccent,
    Color? themeDarkAccent,
    Color? themeSystemAccent,
    Color? onColorSwatch,
  }) {
    return AppColors(
      income: income ?? this.income,
      expense: expense ?? this.expense,
      debtProgress: debtProgress ?? this.debtProgress,
      secondaryContainerSolid:
          secondaryContainerSolid ?? this.secondaryContainerSolid,
      navBarBackground: navBarBackground ?? this.navBarBackground,
      navBarBorder: navBarBorder ?? this.navBarBorder,
      navBarShadow: navBarShadow ?? this.navBarShadow,
      dailyCardBackground: dailyCardBackground ?? this.dailyCardBackground,
      dailyCardOverBackground:
          dailyCardOverBackground ?? this.dailyCardOverBackground,
      headerCollapsedBorder:
          headerCollapsedBorder ?? this.headerCollapsedBorder,
      snackbarBackground: snackbarBackground ?? this.snackbarBackground,
      snackbarForeground: snackbarForeground ?? this.snackbarForeground,
      exportAccent: exportAccent ?? this.exportAccent,
      importAccent: importAccent ?? this.importAccent,
      warningAccent: warningAccent ?? this.warningAccent,
      themeLightAccent: themeLightAccent ?? this.themeLightAccent,
      themeDarkAccent: themeDarkAccent ?? this.themeDarkAccent,
      themeSystemAccent: themeSystemAccent ?? this.themeSystemAccent,
      onColorSwatch: onColorSwatch ?? this.onColorSwatch,
    );
  }

  @override
  AppColors lerp(ThemeExtension<AppColors>? other, double t) {
    if (other is! AppColors) return this;
    return AppColors(
      income: Color.lerp(income, other.income, t)!,
      expense: Color.lerp(expense, other.expense, t)!,
      debtProgress: Color.lerp(debtProgress, other.debtProgress, t)!,
      secondaryContainerSolid: Color.lerp(
        secondaryContainerSolid,
        other.secondaryContainerSolid,
        t,
      )!,
      navBarBackground: Color.lerp(
        navBarBackground,
        other.navBarBackground,
        t,
      )!,
      navBarBorder: Color.lerp(navBarBorder, other.navBarBorder, t)!,
      navBarShadow: Color.lerp(navBarShadow, other.navBarShadow, t)!,
      dailyCardBackground: Color.lerp(
        dailyCardBackground,
        other.dailyCardBackground,
        t,
      )!,
      dailyCardOverBackground: Color.lerp(
        dailyCardOverBackground,
        other.dailyCardOverBackground,
        t,
      )!,
      headerCollapsedBorder: Color.lerp(
        headerCollapsedBorder,
        other.headerCollapsedBorder,
        t,
      )!,
      snackbarBackground: Color.lerp(
        snackbarBackground,
        other.snackbarBackground,
        t,
      )!,
      snackbarForeground: Color.lerp(
        snackbarForeground,
        other.snackbarForeground,
        t,
      )!,
      exportAccent: Color.lerp(exportAccent, other.exportAccent, t)!,
      importAccent: Color.lerp(importAccent, other.importAccent, t)!,
      warningAccent: Color.lerp(warningAccent, other.warningAccent, t)!,
      themeLightAccent: Color.lerp(
        themeLightAccent,
        other.themeLightAccent,
        t,
      )!,
      themeDarkAccent: Color.lerp(themeDarkAccent, other.themeDarkAccent, t)!,
      themeSystemAccent: Color.lerp(
        themeSystemAccent,
        other.themeSystemAccent,
        t,
      )!,
      onColorSwatch: Color.lerp(onColorSwatch, other.onColorSwatch, t)!,
    );
  }
}

class AppTypography {
  static const String textFamily = 'Cairo';
  static const String numericFamily = 'Outfit';

  static TextStyle numeric({
    double? fontSize,
    FontWeight fontWeight = FontWeight.w700,
    Color? color,
    double? height,
    double? letterSpacing,
  }) {
    return TextStyle(
      fontFamily: numericFamily,
      fontFamilyFallback: const [textFamily],
      fontSize: fontSize,
      fontWeight: fontWeight,
      color: color,
      height: height,
      letterSpacing: letterSpacing,
      fontFeatures: const [FontFeature.tabularFigures()],
    );
  }

  static TextStyle heroBalance(Color color) => numeric(
    fontSize: 34,
    fontWeight: FontWeight.w800,
    color: color,
    height: 1.12,
  );

  static TextStyle sectionTitle(Color color) => TextStyle(
    fontFamily: textFamily,
    fontSize: 16,
    fontWeight: FontWeight.w800,
    color: color,
  );

  static TextStyle cardTitle(Color color) => TextStyle(
    fontFamily: textFamily,
    fontSize: 15,
    fontWeight: FontWeight.w700,
    color: color,
  );

  static TextStyle secondary(Color color, {double fontSize = 11.5}) =>
      TextStyle(
        fontFamily: textFamily,
        fontSize: fontSize,
        fontWeight: FontWeight.w500,
        color: color,
      );
}

class AppTheme {
  // Semantic colors
  static const Color incomeColor = Color(0xFF16A34A);
  static const Color expenseColor = Color(0xFFDC2626);
  static const Color debtProgressColor = Color(0xFF16A34A);

  // Shared UI constants
  static const Color snackbarBg = Color(0xFF2B2930);
  static const Color snackbarFg = Color(0xFFF4EFF4);
  static const Color navBarBorder = Color(0x29808080);
  static const Color navBarShadow = Color(0x0F000000);
  static const Color headerCollapsedBorder = Color(0x1F808080);

  // Category & Debt palette (preserves existing category colors)
  static const Color categoryRed = Color(0xFFF44336);
  static const Color categoryPink = Color(0xFFE91E63);
  static const Color categoryPurple = Color(0xFF9C27B0);
  static const Color categoryDeepPurple = Color(0xFF673AB7);
  static const Color categoryIndigo = Color(0xFF3F51B5);
  static const Color categoryBlue = Color(0xFF2196F3);
  static const Color categoryLightBlue = Color(0xFF03A9F4);
  static const Color categoryCyan = Color(0xFF00BCD4);
  static const Color categoryTeal = Color(0xFF009688);
  static const Color categoryGreen = Color(0xFF4CAF50);
  static const Color categoryLightGreen = Color(0xFF8BC34A);
  static const Color categoryLime = Color(0xFFCDDC39);
  static const Color categoryAmber = Color(0xFFFFC107);
  static const Color categoryOrange = Color(0xFFFF9800);
  static const Color categoryDeepOrange = Color(0xFFFF5722);
  static const Color categoryBrown = Color(0xFF795548);
  static const Color categoryBlueGrey = Color(0xFF607D8B);
  static const Color categoryGrey = Color(0xFF9E9E9E);

  static const List<Color> categoryPalette = [
    categoryRed,
    categoryPink,
    categoryPurple,
    categoryDeepPurple,
    categoryIndigo,
    categoryBlue,
    categoryLightBlue,
    categoryCyan,
    categoryTeal,
    categoryGreen,
    categoryLightGreen,
    categoryLime,
    categoryAmber,
    categoryOrange,
    categoryDeepOrange,
    categoryBrown,
  ];

  static const List<Color> debtPalette = [
    categoryTeal,
    categoryBlue,
    categoryPurple,
    categoryOrange,
    categoryGreen,
    categoryPink,
    categoryRed,
    categoryIndigo,
  ];

  static Color categoryColorFromKey(String? key) {
    switch (key?.toLowerCase()) {
      case 'amber':
        return categoryAmber;
      case 'orange':
        return categoryOrange;
      case 'teal':
        return categoryTeal;
      case 'indigo':
        return categoryIndigo;
      case 'brown':
        return categoryBrown;
      case 'blue':
        return categoryBlue;
      case 'purple':
        return categoryPurple;
      case 'emerald':
      case 'green':
        return categoryGreen;
      case 'pink':
        return categoryPink;
      case 'violet':
        return categoryDeepPurple;
      case 'cyan':
        return categoryCyan;
      case 'rose':
      case 'red':
        return categoryRed;
      case 'lime':
        return categoryLime;
      case 'slate':
        return categoryBlueGrey;
      case 'gray':
      case 'grey':
      default:
        return categoryGrey;
    }
  }

  // Manual Light ColorScheme
  static const ColorScheme lightScheme = ColorScheme(
    brightness: Brightness.light,
    primary: Color(0xFF5D5F5F),
    onPrimary: Color(0xFFFFFFFF),
    primaryContainer: Color(0xFFE2E2E2),
    onPrimaryContainer: Color(0xFF1A1C1C),
    secondary: Color(0xFF5D5F5F),
    onSecondary: Color(0xFFFFFFFF),
    secondaryContainer: Color(0x85E4E2E3),
    onSecondaryContainer: Color(0xFF1B1B1C),
    tertiary: Color(0xFF5D5F5F),
    onTertiary: Color(0xFFFFFFFF),
    tertiaryContainer: Color(0x85E4E2E3),
    onTertiaryContainer: Color(0xFF1B1B1C),
    error: Color(0xFFBA1A1A),
    onError: Color(0xFFFFFFFF),
    errorContainer: Color(0xFFFFDAD6),
    onErrorContainer: Color(0xFF410002),
    surface: Color(0xFFFBF9F9),
    onSurface: Color(0xFF1B1B1C),
    onSurfaceVariant: Color(0xFF474748),
    surfaceContainerLowest: Color(0xFFFFFFFF),
    surfaceContainerLow: Color(0xFFF5F3F3),
    surfaceContainer: Color(0xFFEFECEC),
    surfaceContainerHigh: Color(0xFFE9E7E7),
    surfaceContainerHighest: Color(0xFFE5E2E2),
    outline: Color(0xFF777778),
    outlineVariant: Color(0xFFC7C6C7),
    shadow: Color(0x1A000000),
    scrim: Color(0x52000000),
    inverseSurface: Color(0xFF303031),
    onInverseSurface: Color(0xFFF2F0F0),
    inversePrimary: Color(0xFFC6C6C7),
  );

  // Manual Dark ColorScheme
  static const ColorScheme darkScheme = ColorScheme(
    brightness: Brightness.dark,
    primary: Color(0xFFC6C6C7),
    onPrimary: Color(0xFF2F3131),
    primaryContainer: Color(0xFF454747),
    onPrimaryContainer: Color(0xFFE2E2E2),
    secondary: Color(0xFFC7C6C7),
    onSecondary: Color(0xFF2F3131),
    secondaryContainer: Color(0x7A474748),
    onSecondaryContainer: Color(0xFFE4E2E2),
    tertiary: Color(0xFFC7C6C7),
    onTertiary: Color(0xFF2F3131),
    tertiaryContainer: Color(0x7A474748),
    onTertiaryContainer: Color(0xFFE4E2E2),
    error: Color(0xFFFFB4AB),
    onError: Color(0xFF690005),
    errorContainer: Color(0xFF93000A),
    onErrorContainer: Color(0xFFFFDAD6),
    surface: Color(0xFF131314),
    onSurface: Color(0xFFE4E2E2),
    onSurfaceVariant: Color(0xFFC7C6C7),
    surfaceContainerLowest: Color(0xFF0E0E0F),
    surfaceContainerLow: Color(0xFF1B1B1C),
    surfaceContainer: Color(0xFF212122),
    surfaceContainerHigh: Color(0xFF2B2B2C),
    surfaceContainerHighest: Color(0xFF353435),
    outline: Color(0xFF919091),
    outlineVariant: Color(0xFF474748),
    shadow: Color(0x40000000),
    scrim: Color(0x73000000),
    inverseSurface: Color(0xFFE4E2E2),
    onInverseSurface: Color(0xFF1B1B1C),
    inversePrimary: Color(0xFF5D5F5F),
  );

  // Material You Fallback Light ColorScheme
  static final ColorScheme dynamicFallbackLightScheme = lightScheme.copyWith(
    primary: const Color(0xFF006A6A),
    onPrimary: const Color(0xFFFFFFFF),
    primaryContainer: const Color(0xFF9CF1F0),
    onPrimaryContainer: const Color(0xFF002020),
    secondary: const Color(0xFF006A6A),
    onSecondary: const Color(0xFFFFFFFF),
    secondaryContainer: const Color(0x8CCCE8E7),
    onSecondaryContainer: const Color(0xFF051F1F),
    tertiary: const Color(0xFF006A6A),
    onTertiary: const Color(0xFFFFFFFF),
    tertiaryContainer: const Color(0x8CCCE8E7),
    onTertiaryContainer: const Color(0xFF051F1F),
  );

  // Material You Fallback Dark ColorScheme
  static final ColorScheme dynamicFallbackDarkScheme = darkScheme.copyWith(
    primary: const Color(0xFF80D5D4),
    onPrimary: const Color(0xFF003737),
    primaryContainer: const Color(0xFF004F4F),
    onPrimaryContainer: const Color(0xFF9CF1F0),
    secondary: const Color(0xFF80D5D4),
    onSecondary: const Color(0xFF003737),
    secondaryContainer: const Color(0x80324B4B),
    onSecondaryContainer: const Color(0xFFCCE8E7),
    tertiary: const Color(0xFF80D5D4),
    onTertiary: const Color(0xFF003737),
    tertiaryContainer: const Color(0x80324B4B),
    onTertiaryContainer: const Color(0xFFCCE8E7),
  );

  static const AppColors lightColors = AppColors(
    income: incomeColor,
    expense: expenseColor,
    debtProgress: debtProgressColor,
    secondaryContainerSolid: Color(0xFFE4E2E3),
    navBarBackground: Color(0xADFBF9F9),
    navBarBorder: navBarBorder,
    navBarShadow: navBarShadow,
    dailyCardBackground: Color(0x59E2E2E2),
    dailyCardOverBackground: Color(0x73FFDAD6),
    headerCollapsedBorder: headerCollapsedBorder,
    snackbarBackground: snackbarBg,
    snackbarForeground: snackbarFg,
    exportAccent: incomeColor,
    importAccent: Color(0xFF2563EB),
    warningAccent: Color(0xFFD97706),
    themeLightAccent: Color(0xFFD97706),
    themeDarkAccent: categoryIndigo,
    themeSystemAccent: categoryPurple,
    onColorSwatch: Color(0xFFFFFFFF),
  );

  static const AppColors darkColors = AppColors(
    income: incomeColor,
    expense: expenseColor,
    debtProgress: debtProgressColor,
    secondaryContainerSolid: Color(0xFF474748),
    navBarBackground: Color(0xAD131314),
    navBarBorder: navBarBorder,
    navBarShadow: navBarShadow,
    dailyCardBackground: Color(0x59454747),
    dailyCardOverBackground: Color(0x5993000A),
    headerCollapsedBorder: headerCollapsedBorder,
    snackbarBackground: snackbarBg,
    snackbarForeground: snackbarFg,
    exportAccent: incomeColor,
    importAccent: Color(0xFF60A5FA),
    warningAccent: Color(0xFFF59E0B),
    themeLightAccent: Color(0xFFF59E0B),
    themeDarkAccent: Color(0xFF818CF8),
    themeSystemAccent: Color(0xFFC084FC),
    onColorSwatch: Color(0xFFFFFFFF),
  );

  static final AppColors dynamicFallbackLightColors = lightColors.copyWith(
    secondaryContainerSolid: const Color(0xFFCCE8E7),
    dailyCardBackground: const Color(0x479CF1F0),
  );

  static final AppColors dynamicFallbackDarkColors = darkColors.copyWith(
    secondaryContainerSolid: const Color(0xFF324B4B),
    dailyCardBackground: const Color(0x61004F4F),
  );

  static ThemeData buildThemeData({
    required Brightness brightness,
    required bool useDynamicColor,
    ColorScheme? dynamicScheme,
  }) {
    final isLight = brightness == Brightness.light;
    late final ColorScheme colorScheme;
    late final AppColors appColors;

    if (useDynamicColor && dynamicScheme != null) {
      final solidSecondary = dynamicScheme.secondaryContainer;
      colorScheme = dynamicScheme.copyWith(
        secondaryContainer: solidSecondary.withAlpha(isLight ? 0x85 : 0x7A),
      );
      appColors = (isLight ? lightColors : darkColors).copyWith(
        secondaryContainerSolid: solidSecondary,
        navBarBackground: dynamicScheme.surface.withAlpha(0xAD),
        dailyCardBackground: dynamicScheme.primaryContainer.withAlpha(0x59),
        dailyCardOverBackground: dynamicScheme.errorContainer.withAlpha(
          isLight ? 0x73 : 0x59,
        ),
      );
    } else if (useDynamicColor) {
      colorScheme = isLight
          ? dynamicFallbackLightScheme
          : dynamicFallbackDarkScheme;
      appColors = isLight
          ? dynamicFallbackLightColors
          : dynamicFallbackDarkColors;
    } else {
      colorScheme = isLight ? lightScheme : darkScheme;
      appColors = isLight ? lightColors : darkColors;
    }

    return ThemeData(
      useMaterial3: true,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: colorScheme.surface,
      fontFamily: AppTypography.textFamily,
      textTheme: TextTheme(
        displayLarge: TextStyle(
          fontFamily: AppTypography.textFamily,
          color: colorScheme.onSurface,
        ),
        displayMedium: TextStyle(
          fontFamily: AppTypography.textFamily,
          color: colorScheme.onSurface,
        ),
        displaySmall: TextStyle(
          fontFamily: AppTypography.textFamily,
          color: colorScheme.onSurface,
        ),
        headlineLarge: TextStyle(
          fontFamily: AppTypography.textFamily,
          color: colorScheme.onSurface,
        ),
        headlineMedium: TextStyle(
          fontFamily: AppTypography.textFamily,
          color: colorScheme.onSurface,
        ),
        headlineSmall: TextStyle(
          fontFamily: AppTypography.textFamily,
          fontWeight: FontWeight.w800,
          color: colorScheme.onSurface,
        ),
        titleLarge: TextStyle(
          fontFamily: AppTypography.textFamily,
          fontWeight: FontWeight.w800,
          color: colorScheme.onSurface,
        ),
        titleMedium: TextStyle(
          fontFamily: AppTypography.textFamily,
          fontSize: 16,
          fontWeight: FontWeight.w800,
          color: colorScheme.onSurface,
        ),
        titleSmall: TextStyle(
          fontFamily: AppTypography.textFamily,
          fontSize: 15,
          fontWeight: FontWeight.w700,
          color: colorScheme.onSurface,
        ),
        bodyLarge: TextStyle(
          fontFamily: AppTypography.textFamily,
          color: colorScheme.onSurface,
        ),
        bodyMedium: TextStyle(
          fontFamily: AppTypography.textFamily,
          color: colorScheme.onSurface,
        ),
        bodySmall: TextStyle(
          fontFamily: AppTypography.textFamily,
          fontSize: 12,
          color: colorScheme.onSurfaceVariant,
        ),
        labelLarge: TextStyle(
          fontFamily: AppTypography.textFamily,
          fontWeight: FontWeight.w700,
          color: colorScheme.onSurface,
        ),
        labelMedium: TextStyle(
          fontFamily: AppTypography.textFamily,
          fontSize: 12,
          fontWeight: FontWeight.w600,
          color: colorScheme.onSurfaceVariant,
        ),
        labelSmall: TextStyle(
          fontFamily: AppTypography.textFamily,
          fontSize: 11,
          fontWeight: FontWeight.w600,
          color: colorScheme.onSurfaceVariant,
        ),
      ),
      iconTheme: IconThemeData(
        color: colorScheme.onSurface,
        fill: 0,
        weight: 450,
        grade: 0,
        opticalSize: 24,
      ),
      appBarTheme: AppBarTheme(
        backgroundColor: colorScheme.surface,
        foregroundColor: colorScheme.onSurface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        iconTheme: IconThemeData(
          color: colorScheme.onSurface,
          fill: 0,
          weight: 450,
          grade: 0,
          opticalSize: 24,
        ),
        actionsIconTheme: IconThemeData(
          color: colorScheme.onSurface,
          fill: 0,
          weight: 450,
          grade: 0,
          opticalSize: 24,
        ),
        systemOverlayStyle: SystemUiOverlayStyle(
          statusBarColor: Colors.transparent,
          statusBarIconBrightness: isLight ? Brightness.dark : Brightness.light,
        ),
      ),
      cardTheme: CardThemeData(
        elevation: 0,
        color: colorScheme.secondaryContainer,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      ),
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        backgroundColor: colorScheme.primaryContainer,
        foregroundColor: colorScheme.onPrimaryContainer,
        elevation: 3,
        extendedTextStyle: const TextStyle(
          fontFamily: AppTypography.textFamily,
          fontSize: 14,
          fontWeight: FontWeight.w700,
        ),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      ),
      segmentedButtonTheme: SegmentedButtonThemeData(
        style: ButtonStyle(
          backgroundColor: WidgetStateProperty.resolveWith((states) {
            if (states.contains(WidgetState.selected)) {
              return appColors.secondaryContainerSolid;
            }
            return Colors.transparent;
          }),
          foregroundColor: WidgetStateProperty.resolveWith((states) {
            if (states.contains(WidgetState.selected)) {
              return colorScheme.onSecondaryContainer;
            }
            return colorScheme.onSurface;
          }),
          side: WidgetStateProperty.all(
            BorderSide(color: colorScheme.outline, width: 1),
          ),
          shape: WidgetStateProperty.all(
            RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
          ),
          textStyle: WidgetStateProperty.all(
            const TextStyle(
              fontFamily: AppTypography.textFamily,
              fontSize: 13,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: Colors.transparent,
        selectedColor: appColors.secondaryContainerSolid,
        disabledColor: colorScheme.surfaceContainerHighest,
        labelStyle: TextStyle(
          fontFamily: AppTypography.textFamily,
          fontSize: 13,
          fontWeight: FontWeight.w600,
          color: colorScheme.onSurface,
        ),
        secondaryLabelStyle: TextStyle(
          fontFamily: AppTypography.textFamily,
          fontSize: 13,
          fontWeight: FontWeight.w600,
          color: colorScheme.onSecondaryContainer,
        ),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        side: WidgetStateBorderSide.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return BorderSide.none;
          }
          return BorderSide(color: colorScheme.outlineVariant, width: 1);
        }),
        showCheckmark: false,
      ),
      switchTheme: SwitchThemeData(
        trackColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return colorScheme.primary;
          }
          return colorScheme.surfaceContainerHighest;
        }),
        thumbColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return colorScheme.onPrimary;
          }
          return colorScheme.outline;
        }),
        trackOutlineColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return colorScheme.primary;
          }
          return colorScheme.outline;
        }),
        trackOutlineWidth: WidgetStateProperty.all(2),
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: appColors.snackbarBackground,
        contentTextStyle: TextStyle(
          fontFamily: AppTypography.textFamily,
          fontSize: 13,
          fontWeight: FontWeight.w600,
          color: appColors.snackbarForeground,
        ),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        behavior: SnackBarBehavior.floating,
        elevation: 4,
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: colorScheme.surface,
        surfaceTintColor: Colors.transparent,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: colorScheme.surface,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      ),
      extensions: [appColors],
    );
  }
}
