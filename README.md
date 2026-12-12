# Nabih Wallet

![Flutter](https://img.shields.io/badge/Flutter-3.x-02569B?style=flat-square&logo=flutter&logoColor=white)
![Dart](https://img.shields.io/badge/Dart-3.4+-0175C2?style=flat-square&logo=dart&logoColor=white)
![Material 3](https://img.shields.io/badge/Material_3-Dynamic_Color-6750A4?style=flat-square&logo=materialdesign&logoColor=white)
![Android](https://img.shields.io/badge/Android-8.0%2B-3DDC84?style=flat-square&logo=android&logoColor=white)
![License](https://img.shields.io/badge/License-MIT-blue?style=flat-square)

**Nabih Wallet** is a modern, offline-first personal finance, smart budgeting, and debt management application built with **Flutter** and **Material 3**. Designed with full **Arabic (RTL)** and **English (LTR)** support, it keeps all your financial data strictly on your device while offering executive PDF expense reporting and biometric protection.

---

## Features

- **Guided Onboarding**: Fast setup for language, currency (`EGP`, `SAR`, `AED`, `USD`, `EUR`, `GBP`), starting accounts, and budget end date.
- **Overview & Smart Daily Budget**: Real-time net balance, monthly income & spending summary, dynamic daily spending allowance with rollover savings, and budget period end notifications.
- **Multi-Account Management**: Organize money across **Wallet**, **Bank**, **Card**, **Savings**, and **Investment** accounts with drag-and-drop reordering, inter-account transfers, and overdraft warnings.
- **Debts & Installment Tracking**: Track personal debts, loans, credit cards, installments, and business liabilities. Record partial or full payments using quick actions (`25%`, `50%`, `Full`), optionally deduct payments from any account, and review full payment history.
- **Transactions & Monthly Analytics**: Browse transactions month-by-month (`< Month Year >`) or across **All Time**, view **Spent**, **Income**, and **Net Remaining** totals, inspect full category breakdowns with progress bars, and edit or delete entries anytime.
- **Executive PDF Expense Reports**: Export clean, print-ready Material 3 financial statements for a **Selected Month** or **All Months** (including a multi-month comparison page), featuring a multi-color category distribution bar and full Arabic RTL / English LTR support. Supports both **Save to Device** and **Share**.
- **Custom Categories**: Create, edit, and delete expense and income categories with custom icons and colors.
- **Biometric & PIN Security**: Lock the app with Fingerprint / Face ID / Iris authentication and a SHA-256 hashed PIN fallback.
- **Material 3 & Dynamic Color**: Supports Light, Dark, and System themes with Material You dynamic color harmonization.
- **Full Arabic & English Support**: Instant language switching, localized dates and account types, and full Arabic-Indic numeral (`٠-٩`) keyboard input support.
- **Offline Backup & Restore**: Export and restore all accounts, categories, transactions, and debts via local JSON backup files.
- **Home Screen Widget**: Displays your live balance directly on the device home screen.

---

## Download (Android)

Download the latest universal APK (compatible with **Android 8.0+**) directly from the [Releases](https://github.com/ynabih1/Nabih_Wallet/releases) page, or from the latest successful run under the [Actions](https://github.com/ynabih1/Nabih_Wallet/actions) tab.

---

## Tech Stack

- **Framework**: Flutter & Dart (Material 3)
- **State Management**: `provider`
- **Local Storage**: `shared_preferences`
- **PDF Generation & Sharing**: `pdf`, `printing`, `path_provider`, `share_plus`, `file_picker`
- **Security**: `local_auth`, `crypto`
- **Theming & Home Widget**: `dynamic_color`, `home_widget`
- **Localization & Formatting**: `flutter_localizations`, `intl`

---

## Project Structure

~~~text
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
~~~

---

## Getting Started

### Prerequisites

- [Flutter SDK](https://docs.flutter.dev/get-started/install) (`>= 3.22.0`)
- Dart SDK (`>= 3.4.0 < 4.0.0`)
- Android Studio / Xcode / VS Code

### Build & Run Locally

~~~bash
git clone https://github.com/ynabih1/Nabih_Wallet.git
cd Nabih_Wallet
flutter pub get
flutter run
~~~

### Build Release APK

~~~bash
flutter build apk --release
~~~

---

## Privacy Policy

**Nabih Wallet** is 100% offline-first. All accounts, transactions, debts, categories, and settings are stored locally on your device. No personal or financial data is collected, tracked, or transmitted to external servers.

---

## Author

Developed and maintained by **[@ynabih1](https://github.com/ynabih1)**.

If you find this project helpful, feel free to star the repository or open an issue on the [Issues page](https://github.com/ynabih1/Nabih_Wallet/issues).

---

## License & Copyright

Copyright © 2026 **ynabih1 — Nabih Wallet**. All rights reserved under the terms of the [MIT License](LICENSE).

See the [LICENSE](LICENSE) file for full details.
