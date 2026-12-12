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

  static const ColorScheme _htmlLightScheme = ColorScheme(
    brightness: Brightness.light,
    primary: Color(0xFF5D5F5F),
    onPrimary: Color(0xFFFFFFFF),
    primaryContainer: Color(0xFFE2E2E2),
    onPrimaryContainer: Color(0xFF1A1C1C),
    secondary: Color(0xFF5D5F5F),
    onSecondary: Color(0xFFFFFFFF),
    secondaryContainer: Color(0xFFE4E2E3),
    onSecondaryContainer: Color(0xFF1B1B1C),
    tertiary: Color(0xFF5D5F5F),
    onTertiary: Color(0xFFFFFFFF),
    tertiaryContainer: Color(0xFFE4E2E3),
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

  static const ColorScheme _htmlDarkScheme = ColorScheme(
    brightness: Brightness.dark,
    primary: Color(0xFFC6C6C7),
    onPrimary: Color(0xFF2F3131),
    primaryContainer: Color(0xFF454747),
    onPrimaryContainer: Color(0xFFE2E2E2),
    secondary: Color(0xFFC7C6C7),
    onSecondary: Color(0xFF2F3131),
    secondaryContainer: Color(0xFF474748),
    onSecondaryContainer: Color(0xFFE4E2E2),
    tertiary: Color(0xFFC7C6C7),
    onTertiary: Color(0xFF2F3131),
    tertiaryContainer: Color(0xFF474748),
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

  ThemeData _buildThemeData(ColorScheme colorScheme, Brightness brightness) {
    return ThemeData(
      useMaterial3: true,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: colorScheme.surface,
      fontFamily: 'Cairo',
      textTheme: const TextTheme(
        displayLarge: TextStyle(fontFamily: 'Cairo'),
        displayMedium: TextStyle(fontFamily: 'Cairo'),
        displaySmall: TextStyle(fontFamily: 'Cairo'),
        headlineLarge: TextStyle(fontFamily: 'Cairo'),
        headlineMedium: TextStyle(fontFamily: 'Cairo'),
        headlineSmall: TextStyle(fontFamily: 'Cairo'),
        titleLarge: TextStyle(fontFamily: 'Cairo'),
        titleMedium: TextStyle(fontFamily: 'Cairo'),
        titleSmall: TextStyle(fontFamily: 'Cairo'),
        bodyLarge: TextStyle(fontFamily: 'Cairo'),
        bodyMedium: TextStyle(fontFamily: 'Cairo'),
        bodySmall: TextStyle(fontFamily: 'Cairo'),
        labelLarge: TextStyle(fontFamily: 'Cairo'),
        labelMedium: TextStyle(fontFamily: 'Cairo'),
        labelSmall: TextStyle(fontFamily: 'Cairo'),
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
              return colorScheme.secondaryContainer;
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
                lightColorScheme = _htmlLightScheme;
                darkColorScheme = _htmlDarkScheme;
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
