# Nabih Wallet 💳

<p align="center">
  <img src="https://img.shields.io/badge/Flutter-3.x-02569B?logo=flutter&logoColor=white" alt="Flutter"/>
  <img src="https://img.shields.io/badge/Dart-3.4+-0175C2?logo=dart&logoColor=white" alt="Dart"/>
  <img src="https://img.shields.io/badge/Design-Material%203-6750A4?logo=materialdesign&logoColor=white" alt="Material 3"/>
  <img src="https://img.shields.io/badge/Languages-العربية%20%7C%20English-15803D" alt="Languages"/>
  <img src="https://img.shields.io/badge/Privacy-100%25%20Offline-181C24" alt="Offline First"/>
</p>

**Nabih Wallet** is a modern, privacy-first personal finance, budget, and debt tracking app built with **Flutter** and **Material 3**. It supports both **Arabic (RTL)** and **English (LTR)** out of the box and stores all your financial data locally on your device.

**نبيه واليت (Nabih Wallet)** هو تطبيق حديث لإدارة المصروفات، الميزانية اليومية، الحسابات، والديون مبني بـ **Flutter** وتصميم **Material 3**، يدعم اللغتين **العربية (RTL)** و**الإنجليزية (LTR)** ويعمل بالكامل بدون إنترنت مع حفظ جميع بياناتك محلياً على جهازك.

---

## ✨ Features | المميزات

- **Smart Daily Budget & Rollover | ميزانية يومية ذكية:** Automatically calculates your daily allowance based on your remaining balance and target end date, rolling unused savings into the next day.
- **Multi-Account Management | إدارة الحسابات:** Track Wallet, Bank, Card, Savings, and Investment accounts with drag-and-drop reordering and account-to-account transfers.
- **Debts & Installment Payments | متابعة الديون والدفعات:** Track personal debts, loans, cards, and installments; record full or partial payments (`25%`, `50%`, `Full`), optionally deduct payments directly from any account, monitor progress bars, and manage payment history.
- **Transactions & Category Analytics | المعاملات وتحليل الفئات:** Log income, expenses, and transfers, filter by Month or All Time, and view top spending categories with visual progress bars.
- **Professional PDF Expense Reports | تصدير تقارير PDF:** Generate styled Material 3 PDF reports for a **Selected Month** or **All Months** (with a monthly comparison summary page), supporting both Arabic RTL and English LTR, ready to save or share.
- **Custom Categories | فئات مخصصة:** Create, edit, and delete custom income and expense categories with customizable icons and colors.
- **Biometric & PIN Lock | القفل بالبصمة ورمز PIN:** Protect your finances using Fingerprint / Face ID with an encrypted SHA-256 PIN fallback.
- **Material 3 & Material You | مظهر عصري:** Supports Light, Dark, and System theme modes plus dynamic system colors on Android.
- **Backup & Restore | النسخ الاحتياطي والاستعادة:** Export and import all accounts, transactions, categories, and debts as JSON files anytime.
- **Home Screen Widget | ويدجت الشاشة الرئيسية:** View your current balance right from your home screen.

---

## 🛠️ Tech Stack | التقنيات المستخدمة

| Category | Packages |
| :--- | :--- |
| **Framework** | Flutter (Material 3) |
| **State Management** | `provider` |
| **Local Storage** | `shared_preferences` |
| **PDF Reports** | `pdf`, `printing` (Cairo font for Arabic & English) |
| **Security** | `local_auth`, `crypto` (SHA-256 PIN hashing) |
| **Theming & Localization** | `dynamic_color`, `flutter_localizations`, `intl` |
| **Files & Sharing** | `file_picker`, `path_provider`, `share_plus` |
| **Home Widget** | `home_widget` |

---

## 📂 Project Structure | هيكل المشروع

```text
lib/
├── main.dart
├── app.dart
├── model.dart
├── onboarding.dart
├── home.dart
├── controller/
│   └── controller.dart
├── constants/
│   └── app_strings.dart
├── l10n/
│   └── app_localizations.dart
├── manager/
│   ├── language_manager.dart
│   └── theme_manager.dart
├── helper/
│   ├── icon.dart
│   └── pdf_exporter.dart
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
