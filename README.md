# Nabih Wallet

![Flutter](https://img.shields.io/badge/Flutter-3.x-02569B?style=flat-square&logo=flutter&logoColor=white)
![Dart](https://img.shields.io/badge/Dart-3.4+-0175C2?style=flat-square&logo=dart&logoColor=white)
![Material 3](https://img.shields.io/badge/Material_3-Dynamic_Color-6750A4?style=flat-square&logo=materialdesign&logoColor=white)
![Platform](https://img.shields.io/badge/Platform-Android%20%7C%20iOS-3DDC84?style=flat-square)

A modern, privacy-focused personal finance, budgeting, and debt tracking app built with **Flutter** and **Material 3**. All financial data is stored locally on your device with offline support, biometric security, and exportable PDF expense reports.

---

## Features

- **Guided Onboarding**: Quick initial setup for language, preferred currency (EGP, SAR, AED, USD, EUR, GBP), starting accounts, and budget period.
- **Smart Daily Budget & Rollover**: Tracks your remaining balance and calculates a dynamic daily allowance based on days remaining in your budget period, automatically rolling over unspent savings to the following day.
- **Multi-Account Management**: Organize balances across **Wallet**, **Bank**, **Card**, **Savings**, and **Investment** accounts with drag-and-drop reordering, account-to-account transfers, and overdraft warnings.
- **Debts & Payment Tracking**: Track personal debts, loans, credit cards, installments, and business liabilities. Record partial or full payments with quick-fill percentages (`25%`, `50%`, `Full`), optionally deduct payments from an account, and review full payment history.
- **Transactions & Category Analytics**: Filter transactions by **Month** or **All Time**, inspect income vs. spending summaries, view top spending categories with visual progress indicators, and edit or delete entries anytime.
- **PDF Expense Reports**: Export styled Material 3 PDF reports for a **Selected Month** or **All Months** (with a consolidated multi-month summary page). Supports both **Save to Device** and **Share**.
- **Custom Categories**: Add, edit, and delete custom income and expense categories with customizable icons and colors.
- **Biometric & PIN Lock**: Protect your financial data using device biometrics (Fingerprint / Face ID / Iris) with a SHA-256 hashed PIN fallback.
- **Material 3 & Dynamic Color**: Supports Light, Dark, and System themes along with Material You dynamic color harmonization.
- **Bilingual Support**: Full **English (LTR)** and **Arabic (RTL)** localization with instant in-app language switching.
- **Local Backup & Restore**: Export and restore all accounts, categories, transactions, and debts via JSON backup files.
- **Home Screen Widget**: Displays your live current balance directly on your device's home screen.

---

## Tech Stack

- **Framework**: Flutter & Dart (Material 3)
- **State Management**: `provider`
- **Local Persistence**: `shared_preferences`
- **PDF Generation & Sharing**: `pdf`, `printing`, `path_provider`, `share_plus`, `file_picker`
- **Security**: `local_auth`, `crypto`
- **Theming & Widgets**: `dynamic_color`, `home_widget`
- **Localization & Formatting**: `flutter_localizations`, `intl`

---

## Project Structure

```text
lib/
├── main.dart
├── app.dart
├── model.dart
├── onboarding.dart
├── home.dart
├── constants/
│   └── app_strings.dart
├── controller/
│   └── controller.dart
├── helper/
│   ├── icon.dart
│   └── pdf_exporter.dart
├── l10n/
│   └── app_localizations.dart
├── manager/
│   ├── language_manager.dart
│   └── theme_manager.dart
├── tab/
│   ├── overview.dart
│   ├── accounts.dart
│   ├── debts.dart
│   ├── transactions.dart
│   └── settings.dart
├── utils/
│   └── input_formatters.dart
└── widgets/
    └── home_widget_helper.dart
