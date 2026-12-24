<p align="center">
  <img src="assets/icon/app_icon.png" alt="Grocery POS Logo" width="110" />
</p>

<h1 align="center">Grocery POS — Offline-First Point of Sale System</h1>

<p align="center">
  A modern, offline-first Flutter POS application built for Sri Lankan grocery &amp; retail shops.<br />
  Supports fast barcode &amp; weighing-scale billing, customer credit tracking (<strong>ණය පොත</strong>), thermal &amp; web receipt printing, PIN security, and Supabase cloud backup/restore.
</p>

<p align="center">
  <img src="https://img.shields.io/badge/Flutter-Material%203-02569B?logo=flutter&logoColor=white" alt="Flutter Material 3" />
  <img src="https://img.shields.io/badge/Dart-%5E3.13.2-0175C2?logo=dart&logoColor=white" alt="Dart SDK" />
  <img src="https://img.shields.io/badge/State-Riverpod%203-2D8CFF" alt="Riverpod" />
  <img src="https://img.shields.io/badge/Local%20DB-Drift%20SQLite%20%2B%20WASM-003B57?logo=sqlite&logoColor=white" alt="Drift SQLite" />
  <img src="https://img.shields.io/badge/Cloud-Supabase%20Auth%20%26%20RLS-3ECF8E?logo=supabase&logoColor=white" alt="Supabase" />
</p>

---

## Table of Contents

- [Overview](#overview)
- [Key Features](#key-features)
- [Architecture](#architecture)
- [Tech Stack](#tech-stack)
- [Project Structure](#project-structure)
- [Database Schema](#database-schema)
- [Getting Started](#getting-started)
- [Testing & Code Quality](#testing--code-quality)
- [Platform Support & Notes](#platform-support--notes)
- [Roadmap](#roadmap)

---

## Overview

**Grocery POS** (`pos_system`) is designed to keep daily retail checkout running reliably even without an internet connection. Every sale, stock deduction, and credit repayment is committed atomically to a local **Drift SQLite** database (including **SQLite WASM + IndexedDB** on Flutter Web) and synchronized to **Supabase** on demand with strict per-shop **Row Level Security (RLS)**.

Built with bilingual English + Sinhala UI elements and Sri Lankan Rupee (`Rs.`) currency formatting, it handles both unit-based (`pcs`) and weight/volume (`kg`, `g`, `l`) grocery sales out of the box.

---

## Key Features

### 1. Billing & Checkout
- **Fast Product Selection:** Responsive product grid with live name/barcode search and low-stock indicators.
- **Barcode & Scale Barcode Support:**
  - Camera barcode scanning via `mobile_scanner` and USB/HID scanner input via the search field.
  - Built-in **EAN-13 GS1 weight-embedded scale barcode** decoder (`20–29` prefix + 5-digit PLU + 5-digit grams + Mod-10 checksum).
- **Weight & Amount (`Rs.`) Input Mode:** Sell loose items either by weight (`kg`/`g`/`l`) or by exact rupee amount (`මුදල (Rs.)`) with quick-preset chips and live stock validation.
- **Cart & Stock Protection:** Blocks adding quantities beyond available stock and supports bill-level discounts.
- **Live Cash & Credit Checkout:** Quick cash-tendered buttons (`Exact`, `500`, `1,000`, `2,000`, `5,000`), instant change/shortage calculation, and Credit (`ණයට`) sales linked to registered customers.

### 2. Products & Inventory
- **Product Management:** Add and edit products with live cost-vs-selling profit & margin (`%`) calculation, unit selector (`pcs`, `kg`, `g`, `l`), and custom low-stock alert thresholds.
- **Duplicate Barcode Guard:** Proactive pre-save duplicate barcode detection with direct navigation to the conflicting product, backed by a SQLite `UNIQUE` constraint.
- **Inventory Overview:** Summary cards for **Total**, **Low Stock**, and **Out of Stock** items with instant filtering.
- **Sample Products Seeder:** Built-in idempotent seeder with Sri Lankan grocery items (English + Sinhala) for quick onboarding and demos.

### 3. Customer Credit Ledger (ණය පොත)
- **Outstanding Balance Dashboard:** Total receivable credit and active credit customer counts at a glance.
- **Search & Filter:** Search customers by name/phone and filter by `All`, `ණය ඇති` (Due), or `Settled`.
- **Atomic Repayments:** Record full or partial credit payments with quick chips (`Full Amount`, `50%`, `Rs. 500`, `Rs. 1,000`), optional notes, and live remaining-balance preview.

### 4. Reports & Bill History
- **Daily Dashboard:** Real-time daily sales total, bill count, estimated profit, margin %, total credit due, and low-stock alerts with one-tap restock links.
- **Bill History (`පරණ බිල්`):** Filter historical bills by date (`Today`, `7 Days`, `All Dates`) and payment type (`All`, `Cash`, `Credit`), search by bill number or customer name, view itemized receipts, and reprint.

### 5. Receipt Printing & Shop Branding
- **Bluetooth Thermal Printing:** ESC/POS receipt generation (`58mm` / `80mm`) via `print_bluetooth_thermal` and `esc_pos_utils_plus`, including monochrome raster **Shop Logo** printing.
- **Web Receipt Printing:** Formatted HTML print dialog (`window.print()`) for Flutter Web deployments.
- **Customizable Shop Settings:** Configure shop name, address, phone number, receipt footer, custom logo, paper width, auto-print toggle, and preview receipts live.

### 6. Offline-First Cloud Backup & Multi-Shop Security
- **Supabase Cloud Backup & Phone Restore:** One-tap incremental sync, full backup, and atomic cloud restore into local SQLite with pending-record counter and offline connectivity banner.
- **Multi-Tenant Isolation (RLS):** Strict PostgreSQL Row Level Security policies (`auth.uid() = user_id`) ensuring every shop account can access only its own data (`anon` revoked).
- **Safe Multi-Shop Account Switch Guard:** Detects when a different shop account signs in on a device containing another shop's local/unsynced data, warns with double confirmation, safely wipes old data/cart/PIN, and restores the new shop's cloud data.
- **Whole-App Owner PIN Lock:** Optional 4-digit POS lock screen with configurable background auto-lock timeout (`Immediately`, `30s`, `1m`, `5m`, `Manual`) and Supabase account-password recovery for forgotten PINs.

---

## Architecture

```mermaid
flowchart TB
    UI["Flutter Material 3 UI\n(Billing · Products · ණය පොත · Reports · Settings)"]
    State["Riverpod 3 Providers & State Notifiers\n(Cart · Checkout · Auth · ShopSwitch · OwnerPIN · Settings)"]
    DAO["Drift DAOs & Atomic Transactions\n(ProductsDao · SalesDao · CustomersDao)"]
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

## Tech Stack

| Layer | Technology |
|---|---|
| **Framework** | Flutter (Material 3), Dart `^3.13.2` |
| **State Management** | `flutter_riverpod` (`^3.5.0`) |
| **Local Database** | `drift` (`^2.36.0`), `sqlite3_flutter_libs`, Web SQLite WASM (`web/sqlite3.wasm`) |
| **Backend & Auth** | `supabase_flutter` (`^2.18.5`) — Auth + PostgreSQL RLS |
| **Barcode Scanning** | `mobile_scanner` (`^7.5.1`) + custom GS1 EAN-13 Scale Barcode Parser |
| **Receipt Printing** | `print_bluetooth_thermal` (`^1.2.5`), `esc_pos_utils_plus` (`^2.0.4`), `image` (`^4.5.4`), Web HTML Print |
| **Local Preferences & Media** | `shared_preferences`, `image_picker`, `connectivity_plus`, `intl`, `uuid` |
| **Code Generation & Linting** | `drift_dev`, `build_runner`, `flutter_lints` |

---

## Project Structure

```text
pos_system/
├── assets/
│   └── icon/app_icon.png
├── supabase/
│   └── rls_security.sql              # Supabase schema, indexes & strict per-shop RLS policies
├── test/
│   └── widget_test.dart              # Unit & widget test suite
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
    │   ├── products/                 # ProductsScreen, AddEditProductScreen & product list provider
    │   ├── reports/                  # DailyReportScreen, BillHistoryScreen & reports provider
    │   └── settings/                 # SettingsScreen, PrinterSetupScreen, ShopSettings & OwnerPin providers
    └── shared/
        └── widgets/                  # AppLockScreen, PinPadDialog, OfflineBanner, EmptyState, PrimaryButton
```

---

## Database Schema

All 6 tables exist identically in local **Drift SQLite** (with client-generated UUIDs and `isSynced` flags) and **Supabase PostgreSQL** (scoped by `user_id uuid references auth.users(id)`):

| Table | Purpose |
|---|---|
| `categories` | Product categories |
| `products` | Inventory items, unique barcodes, units, cost/selling prices, stock & low-stock alert thresholds |
| `customers` | Credit ledger customers (`name`, `phone`, `credit_balance`) |
| `sales` | Completed bill headers (`bill_number`, subtotal, discount, total, paid amount, payment method, status) |
| `sale_items` | Line-item snapshots per bill (`product_name`, `unit_price`, `cost_price`, `qty`, `total_price`) |
| `credit_payments` | Customer debt repayment records (`customer_id`, `amount`, `note`, `created_at`) |

---

## Getting Started

### Prerequisites

- **Flutter SDK** compatible with Dart `^3.13.2`
- A **Supabase** project (for authentication and cloud backup/restore)
- Android device/emulator (recommended for camera barcode scanning & Bluetooth thermal printing) or Chrome (for Flutter Web)

### 1. Clone the Repository

```bash
git clone https://github.com/umindudinal/Mobile-POS-System.git
cd Mobile-POS-System
```

### 2. Install Dependencies

```bash
flutter pub get
```

### 3. Generate Drift Database Code (if modifying tables or DAOs)

```bash
dart run build_runner build --delete-conflicting-outputs
```

### 4. Configure Supabase & Row Level Security

1. Open your **Supabase Dashboard → SQL Editor → New Query**.
2. Paste and run the entire script from [`supabase/rls_security.sql`](supabase/rls_security.sql) to create all 6 tables, indexes, and strict per-shop RLS policies.
3. Update the Supabase project URL and publishable key in [`lib/main.dart`](lib/main.dart):

```dart
await Supabase.initialize(
  url: 'YOUR_SUPABASE_URL',
  publishableKey: 'YOUR_SUPABASE_PUBLISHABLE_KEY',
);
```

### 5. Run the Application

```bash
# Android / connected mobile device
flutter run

# Flutter Web (Chrome)
flutter run -d chrome
```

---

## Testing & Code Quality

Run static analysis:

```bash
dart analyze
```

Run the automated unit & widget test suite (`test/widget_test.dart`):

```bash
flutter test
```

**Current Test Coverage (11 tests):**
- Signed-out `LoginScreen` gate and authenticated main navigation shell + Shop Settings flow
- Cart stock-limit enforcement (`CartNotifier`)
- GS1 EAN-13 weighing-scale barcode parsing & check-digit validation (`ScaleBarcodeParser`)
- `WeightInputDialog` Amount (`Rs.`) to weight calculation
- `BillHistoryScreen` empty-state rendering
- `OwnerPinNotifier` setup, verification, configurable timeout auto-lock, and disable flow
- `AppLockScreen` full-screen lock & 4-digit PIN unlock
- Multi-Shop Account Switch Guard (same-shop preservation, empty-DB auto-switch, and unsynced-data warning + double-confirmed clear & restore)

---

## Platform Support & Notes

| Platform | Local DB | Camera Barcode | Receipt Printing | Notes |
|---|---|---|---|---|
| **Android** | Drift SQLite | Supported (`mobile_scanner`) | Bluetooth ESC/POS Thermal | Add `INTERNET` permission to `android/app/src/main/AndroidManifest.xml` and configure a release keystore & unique `applicationId` in `android/app/build.gradle.kts` before building a production APK. |
| **Web (PWA)** | Drift SQLite WASM + IndexedDB | Supported (browser camera) | Browser HTML Print (`window.print()`) | Uses `web/sqlite3.wasm` for offline local persistence. |
| **Desktop (Windows/macOS/Linux)** | Drift SQLite | USB/HID scanner via search input | Thermal Bluetooth plugin targets mobile | Use browser/web build for HTML printing on desktop. |

---

## Roadmap

Planned enhancements for production hardening and extended retail workflows:

- [ ] **Production Release Readiness:** Android release `INTERNET` permission, Android 12+ runtime Bluetooth permission requests, custom release `applicationId` & signing config, and `--dart-define` Supabase configuration.
- [ ] **Sinhala Thermal Receipt Rendering:** Bitmap/raster rendering for Sinhala Unicode text on ESC/POS Bluetooth thermal printers + original sale timestamp & customer name on thermal reprints.
- [ ] **Scalable Cloud Sync:** Paginated Cloud Restore (handling >1,000 rows per table) and batched upsert sync.
- [ ] **Accounting & Ledger Enhancements:** Subtract bill discounts in Daily Profit reports, Customer Detail & Payment History statement screen, Bill Void / Refund / Return workflow, and Card / QR / Partial Credit payment UI.
- [ ] **Inventory & Reporting Expansion:** Category management UI, product soft-delete/archive, quick restock (+/- adjustments), Weekly/Monthly/Custom Date Range reports, and Cash Drawer reconciliation (Cash sales + Credit collections).
- [ ] **Role & PIN Hardening:** Cashier vs Owner restricted mode, PIN brute-force rate limiting, and secure storage.
