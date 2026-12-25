<p align="center">
  <img src="assets/icon/app_icon.png" alt="Grocery POS Logo" width="110" />
</p>

<h1 align="center">Grocery POS — Offline-First Retail Point of Sale</h1>

<p align="center">
  A fast, modern, offline-first Flutter POS system built for small Sri Lankan grocery &amp; retail shops.<br />
  Features barcode &amp; weighing-scale billing, Hold/Resume bills, Cash/Card/LankaQR/Partial Credit checkout, <strong>WhatsApp Digital Receipts</strong>, Customer Credit Book (<strong>ණය පොත</strong>), atomic Bill Void/Refund, Cash Drawer &amp; multi-period reports, live <strong>English / සිංහල</strong> switching, and Supabase cloud backup/restore.
</p>

<p align="center">
  <img src="https://img.shields.io/badge/Flutter-02569B?style=for-the-badge&logo=flutter&logoColor=white" alt="Flutter" />
  <img src="https://img.shields.io/badge/Dart_3.13-0175C2?style=for-the-badge&logo=dart&logoColor=white" alt="Dart 3.13" />
  <img src="https://img.shields.io/badge/Material_3-6750A4?style=for-the-badge&logo=materialdesign&logoColor=white" alt="Material 3" />
  <img src="https://img.shields.io/badge/Riverpod_3-1E293B?style=for-the-badge&logo=flutter&logoColor=38BDF8" alt="Riverpod 3" />
  <img src="https://img.shields.io/badge/Drift_%2B_SQLite-003B57?style=for-the-badge&logo=sqlite&logoColor=white" alt="Drift + SQLite" />
  <img src="https://img.shields.io/badge/Supabase-3ECF8E?style=for-the-badge&logo=supabase&logoColor=white" alt="Supabase" />
  <img src="https://img.shields.io/badge/WhatsApp_Receipts-25D366?style=for-the-badge&logo=whatsapp&logoColor=white" alt="WhatsApp Receipts" />
</p>

---

## Table of Contents

- [Overview](#overview)
- [Tech Stack](#tech-stack)
- [Key Features](#key-features)
- [Architecture](#architecture)
- [Project Structure](#project-structure)
- [Database Schema](#database-schema)
- [Getting Started](#getting-started)
- [Testing & Code Quality](#testing--code-quality)
- [Platform Support & Notes](#platform-support--notes)
- [Roadmap](#roadmap)

---

## Overview

**Grocery POS** (`pos_system`) is designed specifically for small-scale grocery and retail shops that need reliable, zero-friction checkout — with or without an internet connection and with or without a thermal printer.

Every sale, stock deduction, bill void, category update, and credit repayment commits atomically to a local **Drift SQLite** database (powered by **SQLite WASM + IndexedDB** on Flutter Web) and backs up to **Supabase PostgreSQL** on demand with strict per-shop **Row Level Security (RLS)**.

The app ships with **live English / සිංහල language switching**, Sri Lankan Rupee (`Rs.`) currency formatting, support for both **company-packed SKUs** (`50g`, `100g`, `250g`, `500g`, `1kg`) and **loose weight/volume goods** (`kg`, `g`, `l`), and instant **WhatsApp Digital Receipts** alongside Bluetooth ESC/POS and browser printing.

---

## Tech Stack

<p>
  <img src="https://img.shields.io/badge/Flutter-02569B?style=for-the-badge&logo=flutter&logoColor=white" alt="Flutter" />
  <img src="https://img.shields.io/badge/Dart_3.13-0175C2?style=for-the-badge&logo=dart&logoColor=white" alt="Dart 3.13" />
  <img src="https://img.shields.io/badge/Material_3-6750A4?style=for-the-badge&logo=materialdesign&logoColor=white" alt="Material 3" />
  <img src="https://img.shields.io/badge/Riverpod_3-1E293B?style=for-the-badge&logo=flutter&logoColor=38BDF8" alt="Riverpod 3" />
  <img src="https://img.shields.io/badge/Bilingual_EN_%2F_SI-16A34A?style=for-the-badge" alt="Bilingual EN / SI" />
  <img src="https://img.shields.io/badge/PWA_%2F_Web-5A0FC8?style=for-the-badge&logo=pwa&logoColor=white" alt="PWA / Web" />
  <img src="https://img.shields.io/badge/Android-199900?style=for-the-badge&logo=android&logoColor=white" alt="Android" />
  <img src="https://img.shields.io/badge/Windows-0078D6?style=for-the-badge&logo=windows&logoColor=white" alt="Windows" />
</p>

<p>
  <img src="https://img.shields.io/badge/Drift_ORM_2-003B57?style=for-the-badge&logo=sqlite&logoColor=white" alt="Drift ORM 2" />
  <img src="https://img.shields.io/badge/SQLite_WASM-654FF0?style=for-the-badge&logo=webassembly&logoColor=white" alt="SQLite WASM" />
  <img src="https://img.shields.io/badge/Supabase_2-3ECF8E?style=for-the-badge&logo=supabase&logoColor=white" alt="Supabase 2" />
  <img src="https://img.shields.io/badge/PostgreSQL_%2B_RLS-4169E1?style=for-the-badge&logo=postgresql&logoColor=white" alt="PostgreSQL + RLS" />
  <img src="https://img.shields.io/badge/Bluetooth_ESC%2FPOS-0082FC?style=for-the-badge&logo=bluetooth&logoColor=white" alt="Bluetooth ESC/POS" />
  <img src="https://img.shields.io/badge/WhatsApp_Deep_Link-25D366?style=for-the-badge&logo=whatsapp&logoColor=white" alt="WhatsApp Deep Link" />
  <img src="https://img.shields.io/badge/Mobile_Scanner_%2B_EAN--13-000000?style=for-the-badge" alt="Mobile Scanner + EAN-13" />
</p>

<p>
  <img src="https://img.shields.io/badge/URL_Launcher-EA580C?style=for-the-badge" alt="URL Launcher" />
  <img src="https://img.shields.io/badge/Image_Processing-0D9488?style=for-the-badge" alt="Image Processing" />
  <img src="https://img.shields.io/badge/Connectivity_Plus-0891B2?style=for-the-badge" alt="Connectivity Plus" />
  <img src="https://img.shields.io/badge/Shared_Preferences-334155?style=for-the-badge" alt="Shared Preferences" />
  <img src="https://img.shields.io/badge/Build_Runner-4B32C3?style=for-the-badge&logo=dart&logoColor=white" alt="Build Runner" />
  <img src="https://img.shields.io/badge/Flutter_Lints_6-0284C7?style=for-the-badge&logo=flutter&logoColor=white" alt="Flutter Lints 6" />
  <img src="https://img.shields.io/badge/Tests_32%2F32_Passing-15803D?style=for-the-badge&logo=flutter&logoColor=white" alt="32/32 Tests Passing" />
</p>

| Layer | Packages & Technologies |
|---|---|
| **Framework & UI** | Flutter (Material 3), Dart `^3.13.2`, responsive mobile/tablet/web layouts |
| **State & Localization** | `flutter_riverpod` (`^3.5.0`), live persisted bilingual `AppLanguageNotifier` (English default / සිංහල) |
| **Local Offline Database** | `drift` (`^2.36.0`), `sqlite3_flutter_libs`, Web SQLite WASM (`web/sqlite3.wasm`) + IndexedDB |
| **Cloud Backend & Auth** | `supabase_flutter` (`^2.18.5`) — Email/Password Auth, OTP Password Reset + PostgreSQL RLS |
| **Barcode & Scale Support** | `mobile_scanner` (`^7.5.1`), USB/HID scanner entry, custom GS1 EAN-13 weight-embedded scale parser |
| **Receipts, WhatsApp & Print** | `url_launcher` (`^6.3.3`) for WhatsApp Receipts & Reminders, `print_bluetooth_thermal` (`^1.2.5`), `esc_pos_utils_plus` (`^2.0.4`), `image`, `image_picker`, Web HTML Print |
| **Utilities & Storage** | `connectivity_plus`, `shared_preferences`, `path_provider`, `path`, `intl`, `uuid` |
| **Codegen, Linting & Testing** | `drift_dev`, `build_runner`, `flutter_lints` (`^6.0.0`), `flutter_test` |

---

## Key Features

### 1. Fast POS Billing, Multi-Payment & Hold Bills
- **Responsive Product Grid:** Real-time name/barcode search, stock filters (`All`, `In Stock`, `Low Stock`, `Weight`), and horizontal **Category filter pills**.
- **Barcode & Weighing-Scale Scanning:**
  - Camera scanning via `mobile_scanner` and USB/HID scanner input via the search field.
  - Built-in **EAN-13 GS1 weight-embedded scale barcode** decoder (`20–29` prefix + 5-digit PLU + 5-digit grams + Mod-10 check digit).
  - Unknown barcodes prompt a 1-tap **Add New** action with the scanned barcode pre-filled.
- **Loose Weight & Amount (`Rs.`) Dialog:**
  - 1-tap grocery & spice weight chips (`50g`, `100g`, `250g`, `500g`, `1 kg`, `2 kg` for `kg`; `25g`–`1 kg` for `g`; `250ml`–`1 l` for `l`).
  - Toggle to **By Amount (`Rs.`)** mode (`Rs. 50`, `100`, `200`, `250`, `500`, `1,000`, or safe `Max`) with automatic weight conversion and stock-limit flooring.
- **4-Way Payment Checkout:**
  - **Cash** (with quick-tender buttons `Exact`, `500`, `1,000`, `2,000`, `5,000` & live change/shortage math).
  - **Card** (bank/POS terminal sales tracked separately from physical cash drawer).
  - **LankaQR** (digital QR payments tracked separately from cash).
  - **Credit (`ණයට`) & Partial Credit** (accept an optional upfront cash payment — e.g., `Rs. 1,000` cash now + `Rs. 500` added to customer's credit ledger!).
- **Hold / Park & Resume Bills:** Park an active cart with an optional customer label (`Customer #1`, `Uncle Nimal`), serve the next customer in line, and resume or delete held carts anytime from the persistent amber banner or cart sheet.

### 2. WhatsApp Digital Receipts & Thermal / Web Printing
- **WhatsApp Digital Receipt (No Printer Required):**
  - 1-tap **WhatsApp Receipt** & **Copy** buttons directly on checkout receipts, Bill History, and Customer Statement bills.
  - Formats a clean bilingual itemized receipt with shop details, bill number, date/time, payment method, line items, discounts, totals, balance/credit due, and shop footer.
  - Automatically opens the saved customer's WhatsApp chat (`wa.me/94...`) for credit customers, or prompts an optional walk-in number (or opens WhatsApp's contact picker) for walk-in sales — with automatic clipboard fallback.
- **Bluetooth Thermal & Browser Printing:**
  - ESC/POS `58mm` & `80mm` Bluetooth thermal receipts with monochrome raster **Shop Logo** support.
  - Formatted Chrome/Web HTML printing (`window.print()`) with automatic paper-width styling.

### 3. Products, Pack Sizes & Categories
- **Category Management:** Inline category creation, horizontal category filters on Billing & Products, and safe category deletion.
- **Quick Pack Size Workflow:**
  - 1-tap pack-size chips (`50g`, `100g`, `250g`, `500g`, `1kg`, `200ml`, `500ml`, `1L`) to append or swap pack weights in product names.
  - **Save & Add Next Pack Size** (`50g → 100g → 250g → 500g → 1kg`) to rapidly onboard company-packed spice/grocery lines.
- **Margin & Stock Control:** Live profit & margin (`%`) preview, duplicate barcode guard with jump-to-product action, Low Stock / Out of Stock counters, and a 21-item Sri Lankan grocery sample seeder.

### 4. Customer Credit Book (ණය පොත) & Statements
- **Customer Directory:** Total receivables summary banner, search by name/phone, and `All` / `With Due` / `Settled` filters.
- **Full Customer Statement Screen:** Chronological timeline combining all **credit bills** (tappable to view/reprint/void/WhatsApp) and **recorded repayments** with exact dates and notes.
- **Overpayment-Protected Repayments:** Reusable `RecordPaymentDialog` with quick chips (`Full Amount`, `50%`, `Rs. 500`, `Rs. 1,000`) that prevents recording payments exceeding the balance due.
- **1-Tap WhatsApp Credit Reminder:** Normalizes Sri Lankan phone numbers (`077...`, `+94...`, `77...` → `9477...`) and sends a polite English or Sinhala payment reminder via WhatsApp (plus 1-tap Phone Call & Edit/Delete customer).

### 5. Atomic Bill Void / Refund
- Cancel/refund any completed bill from **Bill History** or **Customer Statement** (protected by 4-digit PIN confirmation when App PIN Lock is enabled).
- **Atomic SQLite Transaction:** Marks the sale `voided`, restores all sold item quantities back to `Products.stockQty`, deducts any unpaid credit amount from `Customers.creditBalance`, and excludes voided bills from sales totals, cash drawer, and net profit.

### 6. Cash Drawer Summary & Multi-Period Reports
- **Date Period Selector:** Instant **Today**, **7 Days**, **This Month**, and **Custom Date Range** reports.
- **Cash Drawer Reconciliation:** Clearly calculates `Cash Sales (+ Partial Credit Cash) + Credit Payments Collected = Expected Cash in Drawer`, while separating **Card**, **LankaQR**, and **New Credit Sales**.
- **Top 5 Selling Products & Net Profit:** Revenue-ranked best-sellers with progress bars, accurate net profit (subtracting bill discounts & excluding voided bills), low-stock restock shortcuts, and **1-Tap WhatsApp / Copy Report Summary**.
- **Bill History (`පරණ බිල්`):** Filter by date (`Today`, `7 Days`, `All`) and type (`All`, `Cash`, `Card`, `LankaQR`, `Credit`, `Voided`), search by bill number or customer name, inspect receipts, void, print, or share on WhatsApp.

### 7. Categorized Settings, Bilingual UI & Cloud Security
- **Organized Settings Hub:** Dedicated sub-pages for **Shop Profile** (with Live Receipt Preview & Logo), **General & Printer** (Live **English / සිංහල** switch, paper size, auto-print), **Security & Privacy**, and **Cloud Backup & Data**.
- **Password Reset (Email OTP + Recovery Link):** Built-in `ForgotPasswordScreen` supporting 6/8-digit OTP verification and recovery deep links, accompanied by a branded HTML email template ([`supabase/email_templates/reset_password.html`](supabase/email_templates/reset_password.html)).
- **Offline-First Cloud Backup & Phone Restore:** Incremental or full backup and atomic `Merge` / `Replace All` cloud restore with strict per-shop **PostgreSQL RLS** ([`supabase/rls_security.sql`](supabase/rls_security.sql)).
- **Multi-Shop Account Switch Guard & App PIN Lock:** Protects unsynced local data when switching shop accounts on the same device, plus optional 4-digit whole-app PIN lock with configurable auto-lock timer (`Immediately`, `30s`, `1m`, `5m`) and account-password PIN recovery.

---

## Architecture

```mermaid
flowchart TB
    UI["Flutter Material 3 UI (Bilingual EN / SI)\nBilling · Products · Credit Book · Reports · Settings Hub"]
    State["Riverpod 3 Providers & Notifiers\nCart · HeldBills · Checkout · Reports · Categories · Language · Auth · ShopSwitch · AppPIN"]
    DAO["Drift DAOs & Atomic Transactions\nProductsDao · SalesDao (Complete & Void) · CustomersDao"]
    LocalDB[("Local SQLite\nNative: sqlite3 · Web: WASM + IndexedDB")]
    Sync["SyncService\nIncremental Backup · Merge / Replace Restore"]
    Cloud[("Supabase Cloud\nAuth + OTP Reset + PostgreSQL with Per-Shop RLS")]
    HW["External & Hardware Integrations\nWhatsApp Deep Links · Mobile Scanner · ESC/POS Thermal · Web Print"]

    UI --> State
    UI --> HW
    State --> DAO
    State --> Sync
    DAO --> LocalDB
    Sync <--> LocalDB
    Sync <--> Cloud
    State <--> Cloud
```

---

## Project Structure

```text
pos_system/
├── assets/
│   └── icon/app_icon.png
├── supabase/
│   ├── rls_security.sql                    # 6-table PostgreSQL schema, indexes & strict per-shop RLS
│   └── email_templates/
│       └── reset_password.html             # Branded HTML OTP password-reset email template
├── test/
│   └── widget_test.dart                    # Automated unit & widget test suite (32 passing tests)
├── web/
│   ├── index.html
│   ├── manifest.json
│   └── sqlite3.wasm                        # SQLite WebAssembly binary for Flutter Web
└── lib/
    ├── main.dart                           # App bootstrap & Supabase initialization
    ├── app.dart                            # Auth gate, Password Recovery gate, ShopSwitch guard & PIN lock
    ├── core/
    │   ├── database/
    │   │   ├── app_database.dart           # Drift DB definition, safe migration & PRAGMA foreign_keys
    │   │   ├── connection/                 # Conditional Native vs Web WASM DB connection
    │   │   ├── daos/                       # ProductsDao, SalesDao (completeSale & voidSale), CustomersDao
    │   │   ├── tables/                     # Categories, Products, Customers, Sales, SaleItems, CreditPayments
    │   │   └── sample_products_seeder.dart
    │   ├── l10n/                           # AppLanguageNotifier & bilingual EN / SI AppStrings
    │   ├── network/                        # Web-safe Connectivity & Supabase client providers
    │   ├── services/                       # SyncService, ReceiptBuilder, Thermal & Web printers
    │   ├── theme/                          # Unified Material 3 AppTheme
    │   └── utils/                          # BillNumberGenerator, CurrencyFormatter, ScaleBarcodeParser, WhatsAppHelper
    ├── features/
    │   ├── auth/                           # LoginScreen, ForgotPasswordScreen, ShopSwitchScreen & providers
    │   ├── billing/                        # BillingScreen, BarcodeScannerSheet, WeightInputDialog, HeldBillsSheet, BillReceiptDialog
    │   ├── credit_ledger/                  # CustomersScreen, CustomerDetailScreen, RecordPaymentDialog & credit providers
    │   ├── products/                       # ProductsScreen, AddEditProductScreen & Categories/Product providers
    │   ├── reports/                        # DailyReportScreen, BillHistoryScreen, BillVoidHelper & reports provider
    │   └── settings/                       # SettingsScreen Hub, ShopProfile, GeneralPrinter, Security, CloudBackup, PrinterSetup
    └── shared/
        └── widgets/                        # AppLockScreen, PinPadDialog, OwnerLockGate, OfflineBanner, EmptyState, PrimaryButton
```

---

## Database Schema

All 6 core tables mirror between local **Drift SQLite** (client-generated UUIDs + `isSynced` flags) and **Supabase PostgreSQL** (`user_id uuid references auth.users(id)`):

| Table | Purpose |
|---|---|
| `categories` | Product categories (`id`, `name`, `created_at`) |
| `products` | Inventory items, optional `category_id`, unique `barcode`, `unit`, cost/selling prices, stock & low-stock alerts |
| `customers` | Credit ledger customers (`name`, `phone`, `credit_balance`) |
| `sales` | Bill headers (`bill_number`, subtotal, discount, total, paid amount, payment method: `cash`/`card`/`qr`/`credit`, status: `completed`/`voided`) |
| `sale_items` | Line-item snapshots per bill (`product_name`, `unit_price`, `cost_price`, `qty`, `total_price`) |
| `credit_payments` | Customer debt repayment history (`customer_id`, `amount`, `note`, `created_at`) |

---

## Getting Started

### Prerequisites

- **Flutter SDK** compatible with Dart `^3.13.2`
- A **Supabase** project for authentication and cloud backup/restore
- Android device/emulator (for camera barcode scanning, Bluetooth printing & WhatsApp app) or Chrome (for Flutter Web)

### 1. Clone the Repository

```bash
git clone https://github.com/umindudinal/Mobile-POS-System.git
cd Mobile-POS-System
```

### 2. Install Dependencies

```bash
flutter pub get
```

### 3. Generate Drift Database Code (only when modifying tables/DAOs)

```bash
dart run build_runner build --delete-conflicting-outputs
```

### 4. Configure Supabase, RLS & Password Reset Email

1. Open **Supabase Dashboard → SQL Editor → New Query**.
2. Run [`supabase/rls_security.sql`](supabase/rls_security.sql) to provision all 6 tables, indexes, and strict per-shop RLS policies.
3. *(Optional — for Forgot Password OTP emails)* Configure **Custom SMTP** (e.g., Gmail App Password) under **Authentication → Email**, and paste [`supabase/email_templates/reset_password.html`](supabase/email_templates/reset_password.html) into **Authentication → Email Templates → Reset Password**.
4. Configure your Supabase URL and publishable key in [`lib/main.dart`](lib/main.dart).

### 5. Run the App

```bash
# Android / connected mobile device
flutter run

# Flutter Web (Chrome)
flutter run -d chrome
```

---

## Testing & Code Quality

```bash
# Static analysis (0 errors, 0 warnings)
dart analyze

# Full unit & widget test suite (32/32 passing)
flutter test
```

**Automated Test Coverage (`test/widget_test.dart` — 32 Tests):**
- **Authentication & Recovery:** Login gate, Forgot Password 6/8-digit OTP reset flow, Password Recovery link screen, and Multi-Shop Account Switch Guard (same-shop preservation, empty-DB auto-switch, unsynced-data warning & confirmed clear).
- **Billing, Cart & Hold Bills:** Stock-limit enforcement, GS1 EAN-13 scale barcode parsing & Mod-10 check digit, `WeightInputDialog` (`50g`/`100g` spice presets, `By Amount Rs.`, safe `Max Rs.`), and Hold/Resume bill parking (`HeldBillsNotifier` & `HeldBillsBottomSheet`).
- **Payments, Receipts & WhatsApp:** Partial Credit due vs Card/LankaQR balance math, `WhatsAppHelper` phone normalization + EN/SI credit reminders + EN/SI digital receipts + report summaries, and `BillReceiptDialog` WhatsApp share / walk-in phone prompt.
- **Credit Book & Bill Void:** `RecordPaymentDialog` overpayment blocking, `CustomerDetailScreen` statement timeline, `BillHistoryScreen` payment & voided filters, and `BillReceiptDialog` void controls.
- **Products, Reports & Settings:** Pack-size formatting & progression, Categorized Settings Hub navigation, live EN ↔ සිංහල language switching, web-safe connectivity state, `DailyReportScreen` periods / Cash Drawer / Top Selling items, and `OwnerPinNotifier` + `AppLockScreen` PIN lock.

---

## Platform Support & Notes

| Platform | Local DB | Barcode Input | Receipts & Printing |
|---|---|---|---|
| **Android** | Drift SQLite | Camera (`mobile_scanner`) + USB HID | WhatsApp Digital Receipt + Bluetooth ESC/POS Thermal (`58mm`/`80mm`) |
| **Web (PWA)** | Drift SQLite WASM + IndexedDB | Browser Camera + USB HID | WhatsApp Web Receipt + Browser HTML Print (`window.print()`) |
| **Windows / Desktop** | Drift SQLite | USB/HID Scanner | WhatsApp Web / Copy Receipt (use Web build for HTML printing) |

> **Before Android Play Store / Release Distribution:** Add `<uses-permission android:name="android.permission.INTERNET" />` and Android 12+ Bluetooth runtime permissions in `android/app/src/main/AndroidManifest.xml`, set a unique `applicationId` and release signing keystore in `android/app/build.gradle.kts`, and load Supabase credentials via `--dart-define`.

---

## Roadmap

- [x] **Categories & Multi-Size Pack Workflow:** Category CRUD/filters, quick pack-size chips, Save & Add Next Size, and `50g`/`100g` loose spice presets.
- [x] **Categorized Settings, Bilingual UI & Password Reset:** Modular Settings Hub, live English/සිංහල toggle, and OTP + HTML email Forgot Password flow.
- [x] **Customer Statement & WhatsApp Integration:** Full credit timeline, overpayment guard, 1-tap WhatsApp credit reminders, and **WhatsApp Digital Receipts**.
- [x] **Accounting, Hold Bills & Multi-Payment:** Atomic Bill Void/Refund, Cash Drawer reconciliation, Today/7-Day/Month/Custom reports, Top Selling products, Cash/Card/LankaQR/Partial Credit, and Hold/Resume bills.
- [ ] **Android Release Hardening:** Manifest permissions (`INTERNET` + Android 12+ Bluetooth), custom `applicationId`, release keystore signing, and `--dart-define` environment config.
- [ ] **Sinhala Thermal Receipt Rasterization:** Monochrome bitmap rendering for Sinhala Unicode text on ESC/POS thermal printers.
- [ ] **Multi-Cashier / Staff Mode (Future Growth):** Optional role-based staff PINs & per-cashier sales breakdown for larger multi-staff shops.
- [ ] **Scalable Cloud Sync:** Paginated Cloud Restore (>1,000 rows per table) and batched upsert sync.
