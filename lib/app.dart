import 'package:dynamic_color/dynamic_color.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:provider/provider.dart';
import 'package:wallet/controller/controller.dart';
import 'package:wallet/l10n/app_localizations.dart';
import 'package:wallet/manager/language_manager.dart';
import 'package:wallet/manager/theme_manager.dart';

class walletApp extends StatelessWidget {
  const walletApp({super.key});

  static const ColorScheme _neutralLightScheme = ColorScheme(
    brightness: Brightness.light,
    primary: Color(0xFF3F3F46),
    onPrimary: Color(0xFFFFFFFF),
    primaryContainer: Color(0xFFE5E5E8),
    onPrimaryContainer: Color(0xFF18181B),
    secondary: Color(0xFF52525B),
    onSecondary: Color(0xFFFFFFFF),
    secondaryContainer: Color(0xFFE4E4E8),
    onSecondaryContainer: Color(0xFF18181B),
    tertiary: Color(0xFF52525B),
    onTertiary: Color(0xFFFFFFFF),
    tertiaryContainer: Color(0xFFE4E4E8),
    onTertiaryContainer: Color(0xFF18181B),
    error: Color(0xFFDC2626),
    onError: Color(0xFFFFFFFF),
    errorContainer: Color(0xFFFEE2E2),
    onErrorContainer: Color(0xFF7F1D1D),
    surface: Color(0xFFFBFBFB),
    onSurface: Color(0xFF161618),
    onSurfaceVariant: Color(0xFF6B6B72),
    surfaceContainerLowest: Color(0xFFFFFFFF),
    surfaceContainerLow: Color(0xFFF3F3F5),
    surfaceContainer: Color(0xFFEEEEF0),
    surfaceContainerHigh: Color(0xFFE8E8EB),
    surfaceContainerHighest: Color(0xFFE2E2E6),
    outline: Color(0xFFD4D4D8),
    outlineVariant: Color(0xFFE4E4E7),
    shadow: Color(0x1A000000),
    scrim: Color(0x52000000),
    inverseSurface: Color(0xFF1E1E20),
    onInverseSurface: Color(0xFFF4F4F5),
    inversePrimary: Color(0xFFD4D4D8),
  );

  static const ColorScheme _neutralDarkScheme = ColorScheme(
    brightness: Brightness.dark,
    primary: Color(0xFFE4E4E7),
    onPrimary: Color(0xFF141416),
    primaryContainer: Color(0xFF38383C),
    onPrimaryContainer: Color(0xFFF4F4F5),
    secondary: Color(0xFFA1A1AA),
    onSecondary: Color(0xFF18181B),
    secondaryContainer: Color(0xFF2E2E32),
    onSecondaryContainer: Color(0xFFF4F4F5),
    tertiary: Color(0xFFA1A1AA),
    onTertiary: Color(0xFF18181B),
    tertiaryContainer: Color(0xFF2E2E32),
    onTertiaryContainer: Color(0xFFF4F4F5),
    error: Color(0xFFF87171),
    onError: Color(0xFF450A0A),
    errorContainer: Color(0xFF4C1D1D),
    onErrorContainer: Color(0xFFFECACA),
    surface: Color(0xFF121213),
    onSurface: Color(0xFFF4F4F5),
    onSurfaceVariant: Color(0xFF9E9EA7),
    surfaceContainerLowest: Color(0xFF0D0D0E),
    surfaceContainerLow: Color(0xFF1B1B1D),
    surfaceContainer: Color(0xFF222225),
    surfaceContainerHigh: Color(0xFF2A2A2E),
    surfaceContainerHighest: Color(0xFF323236),
    outline: Color(0xFF3F3F45),
    outlineVariant: Color(0xFF2C2C30),
    shadow: Color(0x40000000),
    scrim: Color(0x73000000),
    inverseSurface: Color(0xFFF4F4F5),
    onInverseSurface: Color(0xFF18181B),
    inversePrimary: Color(0xFF3F3F46),
  );

  ThemeData _buildThemeData(ColorScheme colorScheme, Brightness brightness) {
    return ThemeData(
      useMaterial3: true,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: colorScheme.surface,
      fontFamily: 'Outfit',
      textTheme: const TextTheme(
        displayLarge: TextStyle(fontFamily: 'NoyhR'),
        displayMedium: TextStyle(fontFamily: 'NoyhR'),
        displaySmall: TextStyle(fontFamily: 'NoyhR'),
        headlineLarge: TextStyle(fontFamily: 'NoyhR'),
        headlineMedium: TextStyle(fontFamily: 'NoyhR'),
        headlineSmall: TextStyle(fontFamily: 'NoyhR'),
        titleLarge: TextStyle(fontFamily: 'NoyhR'),
      ),
      appBarTheme: AppBarTheme(
        backgroundColor: colorScheme.surface,
        foregroundColor: colorScheme.onSurface,
        elevation: 0,
        scrolledUnderElevation: 0,
        systemOverlayStyle: SystemUiOverlayStyle(
          statusBarColor: Colors.transparent,
          statusBarIconBrightness: brightness == Brightness.light
              ? Brightness.dark
              : Brightness.light,
        ),
      ),
      cardTheme: CardThemeData(
        elevation: 0,
        color: colorScheme.surfaceContainerLow,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      ),
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        backgroundColor: colorScheme.primaryContainer,
        foregroundColor: colorScheme.onPrimaryContainer,
        elevation: 2,
      ),
      segmentedButtonTheme: SegmentedButtonThemeData(
        style: ButtonStyle(
          backgroundColor: WidgetStateProperty.resolveWith((states) {
            if (states.contains(WidgetState.selected)) {
              return colorScheme.primaryContainer;
            }
            return Colors.transparent;
          }),
          foregroundColor: WidgetStateProperty.resolveWith((states) {
            if (states.contains(WidgetState.selected)) {
              return colorScheme.onPrimaryContainer;
            }
            return colorScheme.onSurface;
          }),
          side: WidgetStateProperty.all(
            BorderSide(color: colorScheme.outline, width: 1),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => ThemeManager()),
        ChangeNotifierProvider(create: (_) => LanguageManager()),
      ],
      child: Consumer2<ThemeManager, LanguageManager>(
        builder: (context, themeManager, languageManager, _) {
          if (!languageManager.isInitialized) {
            return const MaterialApp(
              home: Scaffold(body: Center(child: CircularProgressIndicator())),
              debugShowCheckedModeBanner: false,
            );
          }

          return DynamicColorBuilder(
            builder: (ColorScheme? lightDynamic, ColorScheme? darkDynamic) {
              ColorScheme lightColorScheme;
              ColorScheme darkColorScheme;

              if (themeManager.useDynamicColor &&
                  lightDynamic != null &&
                  darkDynamic != null) {
                lightColorScheme = lightDynamic.harmonized();
                darkColorScheme = darkDynamic.harmonized();
              } else {
                lightColorScheme = _neutralLightScheme;
                darkColorScheme = _neutralDarkScheme;
              }

              return MaterialApp(
                title: 'Nabih Wallet',
                theme: _buildThemeData(lightColorScheme, Brightness.light),
                darkTheme: _buildThemeData(darkColorScheme, Brightness.dark),
                themeMode: themeManager.themeMode,
                locale: languageManager.locale,
                localizationsDelegates: const [
                  AppLocalizations.delegate,
                  GlobalMaterialLocalizations.delegate,
                  GlobalWidgetsLocalizations.delegate,
                  GlobalCupertinoLocalizations.delegate,
                ],
                supportedLocales: const [Locale('en', ''), Locale('ar', '')],
                home: const AppController(),
                debugShowCheckedModeBanner: false,
              );
            },
          );
        },
      ),
    );
  }
}
