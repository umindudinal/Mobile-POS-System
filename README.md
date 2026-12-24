<p align="center">
  <img src="assets/icon/app_icon.png" alt="Grocery POS Logo" width="110" />
</p>

<h1 align="center">Grocery POS — Offline-First Point of Sale System</h1>

<p align="center">
  A modern, offline-first Flutter POS application built for Sri Lankan grocery &amp; retail shops.<br />
  Supports fast barcode &amp; weighing-scale billing, loose &amp; company-packed inventory, customer credit tracking (<strong>ණය පොත</strong>), thermal &amp; web receipt printing, PIN security, and Supabase cloud backup/restore.
</p>

<p align="center">
  <img src="https://img.shields.io/badge/Flutter-02569B?style=for-the-badge&logo=flutter&logoColor=white" alt="Flutter" />
  <img src="https://img.shields.io/badge/Dart_3.13-0175C2?style=for-the-badge&logo=dart&logoColor=white" alt="Dart 3.13" />
  <img src="https://img.shields.io/badge/Material_3-6750A4?style=for-the-badge&logo=materialdesign&logoColor=white" alt="Material 3" />
  <img src="https://img.shields.io/badge/Riverpod_3-1E293B?style=for-the-badge&logo=flutter&logoColor=38BDF8" alt="Riverpod 3" />
  <img src="https://img.shields.io/badge/Drift_%2B_SQLite-003B57?style=for-the-badge&logo=sqlite&logoColor=white" alt="Drift + SQLite" />
  <img src="https://img.shields.io/badge/Supabase-3ECF8E?style=for-the-badge&logo=supabase&logoColor=white" alt="Supabase" />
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

**Grocery POS** (`pos_system`) is built to keep retail checkout running smoothly even when internet connectivity drops. Every sale, stock deduction, category update, and credit repayment commits atomically to a local **Drift SQLite** database (powered by **SQLite WASM + IndexedDB** on Flutter Web) and syncs to **Supabase** on demand with strict per-shop **Row Level Security (RLS)**.

Designed with bilingual English + Sinhala UI elements and Sri Lankan Rupee (`Rs.`) formatting, it supports both **company-packed products** (`50g`, `100g`, `250g`, `500g` packets with barcodes) and **loose weight/volume items** (`kg`, `g`, `l` sold by weight or exact `Rs.` amount).

---

## Tech Stack

<p>
  <img src="https://img.shields.io/badge/Flutter-02569B?style=for-the-badge&logo=flutter&logoColor=white" alt="Flutter" />
  <img src="https://img.shields.io/badge/Dart_3.13-0175C2?style=for-the-badge&logo=dart&logoColor=white" alt="Dart 3.13" />
  <img src="https://img.shields.io/badge/Material_3-6750A4?style=for-the-badge&logo=materialdesign&logoColor=white" alt="Material 3" />
  <img src="https://img.shields.io/badge/Riverpod_3-1E293B?style=for-the-badge&logo=flutter&logoColor=38BDF8" alt="Riverpod 3" />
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
  <img src="https://img.shields.io/badge/Mobile_Scanner_%2B_EAN--13-000000?style=for-the-badge" alt="Mobile Scanner + EAN-13" />
</p>

<p>
  <img src="https://img.shields.io/badge/Image_Processing-0D9488?style=for-the-badge" alt="Image Processing" />
  <img src="https://img.shields.io/badge/Connectivity_Plus-0891B2?style=for-the-badge" alt="Connectivity Plus" />
  <img src="https://img.shields.io/badge/Shared_Preferences-334155?style=for-the-badge" alt="Shared Preferences" />
  <img src="https://img.shields.io/badge/Build_Runner-4B32C3?style=for-the-badge&logo=dart&logoColor=white" alt="Build Runner" />
  <img src="https://img.shields.io/badge/Flutter_Lints_6-0284C7?style=for-the-badge&logo=flutter&logoColor=white" alt="Flutter Lints 6" />
  <img src="https://img.shields.io/badge/Flutter_Test-16A34A?style=for-the-badge&logo=flutter&logoColor=white" alt="Flutter Test" />
</p>

| Layer | Packages & Technologies |
|---|---|
| **Framework & UI** | Flutter (Material 3), Dart `^3.13.2`, responsive mobile/tablet/web layouts |
| **State Management** | `flutter_riverpod` (`^3.5.0`) |
| **Local Offline Database** | `drift` (`^2.36.0`), `sqlite3_flutter_libs`, Web SQLite WASM (`web/sqlite3.wasm`) + IndexedDB |
| **Cloud Backend & Auth** | `supabase_flutter` (`^2.18.5`) — Email/Password Auth + PostgreSQL Row Level Security (RLS) |
| **Barcode & Scale Support** | `mobile_scanner` (`^7.5.1`), USB/HID scanner input, custom GS1 EAN-13 weight-embedded scale parser |
| **Receipt Printing & Media** | `print_bluetooth_thermal` (`^1.2.5`), `esc_pos_utils_plus` (`^2.0.4`), `image` (`^4.5.4`), `image_picker`, Web HTML Print |
| **Utilities & Storage** | `connectivity_plus`, `shared_preferences`, `path_provider`, `path`, `intl`, `uuid` |
| **Codegen, Linting & Testing** | `drift_dev`, `build_runner`, `flutter_lints` (`^6.0.0`), `flutter_test` |

---

## Key Features

### 1. Fast Billing & Checkout
- **Responsive Product Grid:** Live name/barcode search, stock filters (`All`, `In Stock`, `Low Stock`, `Weight`), and horizontal **Category filter pills**.
- **Barcode & Weighing-Scale Scanning:**
  - Camera scanning via `mobile_scanner` and USB/HID scanner entry via the search bar.
  - Built-in **EAN-13 GS1 weight-embedded scale barcode** decoder (`20–29` prefix + 5-digit PLU + 5-digit grams + Mod-10 check digit).
  - Unknown scanned barcodes offer a one-tap **Add New** action that pre-fills the scanned barcode.
- **Loose Weight & Amount (`Rs.`) Dialog:**
  - 1-tap grocery & spice presets (`50g`, `100g`, `250g`, `500g`, `1 kg`, `2 kg` for `kg`; `25g`, `50g`, `100g`, `250g`, `500g`, `1 kg` for `g`; `250ml`, `500ml`, `1 l` for `l`).
  - Switch seamlessly to **Amount (`මුදල Rs.`) mode** to sell by rupee value (`Rs. 50`, `100`, `200`, `250`, `500`, `1,000`, or `Max`) with automatic weight calculation and stock clamping.
- **Cart & Checkout Controls:** Stock-limit enforcement, bill-level discounts, quick cash-tendered buttons (`Exact`, `500`, `1,000`, `2,000`, `5,000`), live change/shortage breakdown, and Cash / Credit (`ණයට`) checkout.

### 2. Products, Pack Sizes & Categories
- **Category Management:** Create categories inline from Products or Add/Edit screens, filter Products & Billing by category, and safely delete categories (detaching linked products atomically).
- **Quick Pack Size Workflow:**
  - One-tap pack-size chips (`50g`, `100g`, `250g`, `500g`, `1kg`, `200ml`, `500ml`, `1L`) that smartly append or swap pack sizes in product names.
  - **Save & Add Next Pack Size** flow (`50g → 100g → 250g → 500g → 1kg`) to rapidly add multi-size company packets while preserving category and unit.
- **Pricing, Margin & Validation:** Live profit & margin (`%`) preview, non-negative numeric validation, duplicate barcode protection with direct jump to conflicting items, and stock status summary cards.
- **Sample Data Seeder:** Idempotent seeder with 6 Sri Lankan grocery categories and 21 sample items (including loose spices and company-packed `50g`/`100g`/`250g` spice packets).

### 3. Customer Credit Ledger (ණය පොත)
- **Receivables Overview:** Total outstanding credit and active due customer counts at a glance.
- **Search & Filter:** Search by name or phone and filter by `All`, `ණය ඇති` (Due), or `Settled`.
- **Atomic Repayments:** Record full or partial payments with quick-amount chips (`Full Amount`, `50%`, `Rs. 500`, `Rs. 1,000`), notes, and live remaining-balance preview.

### 4. Reports & Bill History
- **Daily Dashboard:** Real-time daily sales, bill count, estimated profit, margin %, total credit due, and low-stock alerts with direct restock navigation.
- **Bill History (`පරණ බිල්`):** Filter by date range (`Today`, `7 Days`, `All Dates`) and payment method (`All`, `Cash`, `Credit`), search by bill number or customer name, inspect itemized receipts, and reprint.

### 5. Receipt Printing & Shop Branding
- **Bluetooth Thermal Printing:** ESC/POS receipt builder (`58mm` / `80mm`) with monochrome raster **Shop Logo** support.
- **Web Receipt Printing:** Formatted browser HTML printing (`window.print()`) for Flutter Web.
- **Shop Settings:** Customize shop name, address, phone, footer text, logo image, paper width, auto-print toggle, and live receipt preview.

### 6. Offline-First Cloud Sync & Multi-Shop Security
- **Supabase Cloud Backup & Phone Restore:** Incremental sync, full backup, and atomic cloud restore into local SQLite with pending-record counter and offline banner.
- **Strict Multi-Tenant Isolation (RLS):** PostgreSQL Row Level Security policies (`auth.uid() = user_id`, `anon` revoked) via [`supabase/rls_security.sql`](supabase/rls_security.sql).
- **Multi-Shop Account Switch Guard:** Detects account switches on devices holding another shop's local/unsynced data, prompts with double confirmation, atomically clears old data/cart/PIN, and auto-restores the new shop's cloud records.
- **Whole-App Owner PIN Lock:** Optional 4-digit PIN overlay with configurable auto-lock timeout (`Immediately`, `30s`, `1m`, `5m`, `Manual`) and account-password PIN recovery.

---

## Architecture

```mermaid
flowchart TB
    UI["Flutter Material 3 UI\n(Billing · Products · ණය පොත · Reports · Settings)"]
    State["Riverpod 3 Providers & State Notifiers\n(Cart · Checkout · Categories · Auth · ShopSwitch · OwnerPIN · Settings)"]
    DAO["Drift DAOs & Atomic Transactions\n(ProductsDao · SalesDao · CustomersDao · Categories)"]
    LocalDB[("Local SQLite\nNative: sqlite3 · Web: WASM + IndexedDB")]
    Sync["SyncService\n(Backup · Restore · Clear)"]
    Cloud[("Supabase Cloud\nAuth + PostgreSQL with Per-Shop RLS")]
    HW["Hardware Services\n(Mobile Scanner · ESC/POS Thermal Printer · Web Print)"]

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
│   └── rls_security.sql              # Supabase schema, indexes & strict per-shop RLS policies
├── test/
│   └── widget_test.dart              # Automated unit & widget test suite (15 tests)
├── web/
│   ├── index.html
│   ├── manifest.json
│   └── sqlite3.wasm                  # SQLite WebAssembly binary for Flutter Web
└── lib/
    ├── main.dart                     # App bootstrap & Supabase initialization
    ├── app.dart                      # Auth gate, ShopSwitch guard, PIN lock overlay & MainShell
    ├── core/
    │   ├── database/
    │   │   ├── app_database.dart     # Drift database definition & PRAGMA foreign_keys
    │   │   ├── connection/           # Conditional Native vs Web WASM DB connection
    │   │   ├── daos/                 # ProductsDao, SalesDao, CustomersDao
    │   │   ├── tables/               # Categories, Products, Customers, Sales, SaleItems, CreditPayments
    │   │   └── sample_products_seeder.dart
    │   ├── network/                  # Connectivity & Supabase client providers
    │   ├── services/                 # SyncService, ReceiptBuilder, Thermal & Web printers
    │   ├── theme/                    # Unified Material 3 AppTheme
    │   └── utils/                    # BillNumberGenerator, CurrencyFormatter, ScaleBarcodeParser
    ├── features/
    │   ├── auth/                     # LoginScreen, ShopSwitchScreen, Auth & ShopSwitch providers
    │   ├── billing/                  # BillingScreen, BarcodeScannerSheet, WeightInputDialog, BillReceiptDialog
    │   ├── credit_ledger/            # CustomersScreen (ණය පොත) & credit provider
    │   ├── products/                 # ProductsScreen, AddEditProductScreen, Categories & Product providers
    │   ├── reports/                  # DailyReportScreen, BillHistoryScreen & reports provider
    │   └── settings/                 # SettingsScreen, PrinterSetupScreen, ShopSettings & OwnerPin providers
    └── shared/
        └── widgets/                  # AppLockScreen, PinPadDialog, OfflineBanner, EmptyState, PrimaryButton
```

---

## Database Schema

All 6 tables mirror between local **Drift SQLite** (client UUIDs + `isSynced` flags) and **Supabase PostgreSQL** (`user_id uuid references auth.users(id)`):

| Table | Purpose |
|---|---|
| `categories` | Product categories (`id`, `name`, `created_at`) |
| `products` | Inventory items, optional `category_id`, unique `barcode`, `unit`, cost/selling prices, stock & low-stock alerts |
| `customers` | Credit ledger customers (`name`, `phone`, `credit_balance`) |
| `sales` | Completed bill headers (`bill_number`, subtotal, discount, total, paid amount, payment method, status) |
| `sale_items` | Line-item snapshots per bill (`product_name`, `unit_price`, `cost_price`, `qty`, `total_price`) |
| `credit_payments` | Customer debt repayment history (`customer_id`, `amount`, `note`, `created_at`) |

---

## Getting Started

### Prerequisites

- **Flutter SDK** compatible with Dart `^3.13.2`
- A **Supabase** project for authentication and cloud backup/restore
- Android device/emulator (for camera barcode scanning & Bluetooth thermal printing) or Chrome (for Flutter Web)

### 1. Clone the Repository

```bash
git clone https://github.com/umindudinal/Mobile-POS-System.git
cd Mobile-POS-System
```

### 2. Install Dependencies

```bash
flutter pub get
```

### 3. Generate Drift Database Code (when changing tables/DAOs)

```bash
dart run build_runner build --delete-conflicting-outputs
```

### 4. Configure Supabase & Row Level Security

1. Open **Supabase Dashboard → SQL Editor → New Query**.
2. Run the full script from [`supabase/rls_security.sql`](supabase/rls_security.sql) to provision all 6 tables, indexes, and per-shop RLS policies.
3. Update the Supabase credentials in [`lib/main.dart`](lib/main.dart):

```dart
await Supabase.initialize(
  url: 'YOUR_SUPABASE_URL',
  publishableKey: 'YOUR_SUPABASE_PUBLISHABLE_KEY',
);
```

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
# Static analysis
dart analyze

# Unit & widget test suite
flutter test
```

**Current Test Suite (15 Passing Tests):**
- Auth gate (`LoginScreen`) and authenticated navigation shell + Shop Settings flow
- Cart stock-limit enforcement (`CartNotifier`)
- GS1 EAN-13 scale barcode parsing & Mod-10 checksum verification (`ScaleBarcodeParser`)
- `WeightInputDialog` Amount (`Rs.`) mode, 1-tap `50g`/`100g` spice chips, and safe `Max (Rs.)` flooring
- `AddEditProductScreen` pack-size name formatting, `50g → 100g → 250g → 500g → 1kg` progression, barcode pre-fill & category selector
- `BillHistoryScreen` empty-state rendering
- `OwnerPinNotifier` setup, timeout auto-lock, and full-screen `AppLockScreen` PIN unlock
- Multi-Shop Account Switch Guard (same-shop preservation, empty-DB auto-switch, and unsynced-data warning + confirmed wipe & restore)

---

## Platform Support & Notes

| Platform | Local DB | Barcode Input | Receipt Printing | Production Notes |
|---|---|---|---|---|
| **Android** | Drift SQLite | Camera (`mobile_scanner`) + USB HID | Bluetooth ESC/POS Thermal | Add `INTERNET` permission in `android/app/src/main/AndroidManifest.xml`, request Android 12+ runtime Bluetooth permissions, and configure a release `applicationId` & keystore in `android/app/build.gradle.kts` before publishing. |
| **Web (PWA)** | Drift SQLite WASM + IndexedDB | Browser Camera + USB HID | Browser HTML Print (`window.print()`) | Powered by `web/sqlite3.wasm` for offline storage. |
| **Windows / Desktop** | Drift SQLite | USB/HID Scanner | Use Web build for HTML printing | Bluetooth thermal plugin targets mobile platforms. |

---

## Roadmap

- [x] **Categories & Multi-Size Pack Workflow:** Category CRUD/filters, quick pack-size chips, Save & Add Next Size flow, and `50g`/`100g` loose spice presets.
- [ ] **Production Release Readiness:** Android release `INTERNET` & Android 12+ Bluetooth runtime permissions, custom `applicationId` & signing config, and `--dart-define` Supabase config.
- [ ] **Sinhala Thermal Receipt Rendering:** Monochrome raster/bitmap rendering for Sinhala Unicode text on ESC/POS thermal printers + original timestamp & customer name on reprints.
- [ ] **Scalable Cloud Sync:** Paginated Cloud Restore (>1,000 rows per table) and batched upsert sync.
- [ ] **Accounting & Ledger Expansion:** Subtract bill discounts from Daily Profit, Customer Detail & Payment History statement screen, Bill Void / Refund / Return workflow, and Card / QR / Partial Credit checkout UI.
- [ ] **Reporting & Role Hardening:** Weekly/Monthly/Custom date reports, Cash Drawer reconciliation (Cash sales + Credit collections), Cashier vs Owner restricted mode, and PIN brute-force protection.
