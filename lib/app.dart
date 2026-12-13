import 'package:dynamic_color/dynamic_color.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:provider/provider.dart';
import 'package:wallet/controller/controller.dart';
import 'package:wallet/l10n/app_localizations.dart';
import 'package:wallet/manager/language_manager.dart';
import 'package:wallet/manager/theme_manager.dart';
import 'package:wallet/theme/app_theme.dart';

class walletApp extends StatelessWidget {
  const walletApp({super.key});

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
            return MaterialApp(
              theme: AppTheme.buildThemeData(
                brightness: Brightness.light,
                useDynamicColor: false,
              ),
              darkTheme: AppTheme.buildThemeData(
                brightness: Brightness.dark,
                useDynamicColor: false,
              ),
              themeMode: themeManager.themeMode,
              home: const Scaffold(
                body: Center(child: CircularProgressIndicator()),
              ),
              debugShowCheckedModeBanner: false,
            );
          }

          return DynamicColorBuilder(
            builder: (ColorScheme? lightDynamic, ColorScheme? darkDynamic) {
              final hasSystemDynamic =
                  lightDynamic != null && darkDynamic != null;

              return MaterialApp(
                title: 'Nabih Wallet',
                theme: AppTheme.buildThemeData(
                  brightness: Brightness.light,
                  useDynamicColor: themeManager.useDynamicColor,
                  dynamicScheme:
                      themeManager.useDynamicColor && hasSystemDynamic
                          ? lightDynamic.harmonized()
                          : null,
                ),
                darkTheme: AppTheme.buildThemeData(
                  brightness: Brightness.dark,
                  useDynamicColor: themeManager.useDynamicColor,
                  dynamicScheme:
                      themeManager.useDynamicColor && hasSystemDynamic
                          ? darkDynamic.harmonized()
                          : null,
                ),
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
