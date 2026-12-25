import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pos_system/app.dart';
import 'package:pos_system/core/database/app_database.dart';
import 'package:pos_system/core/l10n/app_language_provider.dart';
import 'package:pos_system/core/network/connectivity_provider.dart';
import 'package:pos_system/core/services/sync_service.dart';
import 'package:pos_system/core/utils/scale_barcode_parser.dart';
import 'package:pos_system/core/utils/whatsapp_helper.dart';
import 'package:pos_system/features/auth/providers/auth_provider.dart';
import 'package:pos_system/features/auth/presentation/forgot_password_screen.dart';
import 'package:pos_system/features/auth/presentation/role_selection_screen.dart';
import 'package:pos_system/features/auth/presentation/shop_switch_screen.dart';
import 'package:pos_system/features/auth/providers/shop_switch_provider.dart';
import 'package:pos_system/features/billing/presentation/widgets/bill_receipt_dialog.dart';
import 'package:pos_system/features/billing/presentation/widgets/held_bills_sheet.dart';
import 'package:pos_system/features/billing/presentation/widgets/weight_input_dialog.dart';
import 'package:pos_system/features/billing/providers/cart_provider.dart';
import 'package:pos_system/features/billing/providers/held_bills_provider.dart';
import 'package:pos_system/features/credit_ledger/presentation/customer_detail_screen.dart';
import 'package:pos_system/features/credit_ledger/presentation/record_payment_dialog.dart';
import 'package:pos_system/features/credit_ledger/providers/credit_provider.dart';
import 'package:pos_system/features/products/presentation/add_edit_product_screen.dart';
import 'package:pos_system/features/products/presentation/products_screen.dart';
import 'package:pos_system/features/products/providers/categories_provider.dart';
import 'package:pos_system/features/products/providers/product_list_provider.dart';
import 'package:pos_system/features/reports/presentation/bill_history_screen.dart';
import 'package:pos_system/features/reports/presentation/daily_report_screen.dart';
import 'package:pos_system/features/reports/providers/reports_provider.dart';
import 'package:pos_system/features/settings/presentation/settings_screen.dart';
import 'package:pos_system/features/settings/presentation/staff_management_screen.dart';
import 'package:pos_system/features/settings/providers/owner_pin_provider.dart';
import 'package:pos_system/features/settings/providers/shop_settings_provider.dart';
import 'package:pos_system/features/settings/providers/staff_cashiers_provider.dart';
import 'package:pos_system/shared/widgets/app_lock_screen.dart';
import 'package:pos_system/shared/widgets/staff_switcher_sheet.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _FakeAuthService extends Fake implements AuthService {
  String? resetSentEmail;
  String? verifiedEmail;
  String? verifiedOtp;
  String? updatedPassword;

  @override
  Future<void> sendPasswordReset(String email) async {
    resetSentEmail = email;
  }

  @override
  Future<void> verifyRecoveryOtpAndResetPassword({
    required String email,
    required String otp,
    required String newPassword,
  }) async {
    verifiedEmail = email;
    verifiedOtp = otp;
    updatedPassword = newPassword;
  }

  @override
  Future<void> updatePassword(String newPassword) async {
    updatedPassword = newPassword;
  }
}

class _FakeSyncService extends Fake implements SyncService {
  int totalLocalCount;
  int pendingCount;
  bool clearCalled = false;
  bool restoreCalled = false;
  SyncSummary restoreResult;

  _FakeSyncService({
    this.totalLocalCount = 0,
    this.pendingCount = 0,
    this.restoreResult = const SyncSummary(),
  });

  @override
  Future<int> getTotalLocalRecordCount() async => totalLocalCount;

  @override
  Future<SyncStatusInfo> getStatus() async =>
      SyncStatusInfo(pendingCount: pendingCount);

  @override
  Future<void> clearAllLocalData() async {
    clearCalled = true;
    totalLocalCount = 0;
    pendingCount = 0;
  }

  @override
  Future<SyncSummary> restoreFromCloud({bool replaceLocal = false}) async {
    restoreCalled = true;
    return restoreResult;
  }
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  testWidgets('Shows LoginScreen when user is signed out', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          currentAuthUserProvider.overrideWithValue(null),
        ],
        child: const GroceryPosApp(),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Grocery POS'), findsOneWidget);
    expect(find.text('Sign In to POS'), findsOneWidget);
    expect(find.text('Register'), findsOneWidget);
  });

  testWidgets('POS App loads with bottom navigation and Shop Settings', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          currentAuthUserProvider.overrideWithValue(
            const AuthUserInfo(id: 'user-1', email: 'owner@grocery.lk'),
          ),
          productsListProvider.overrideWith((ref) => Stream.value(const [])),
          categoriesListProvider.overrideWith((ref) => Stream.value(const [])),
          customersListProvider.overrideWith((ref) => Stream.value(const [])),
          isOnlineProvider.overrideWithValue(true),
          syncStatusProvider.overrideWith(
            (ref) async => const SyncStatusInfo(pendingCount: 3),
          ),
          dailyReportProvider.overrideWith(
            (ref) async => const DailyReportData(
              totalSales: 0,
              totalProfit: 0,
              billCount: 0,
              totalCreditBalance: 0,
              lowStockProducts: [],
            ),
          ),
        ],
        child: const GroceryPosApp(),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byType(MaterialApp), findsOneWidget);
    expect(find.byType(NavigationBar), findsOneWidget);
    expect(find.text('My Grocery Shop'), findsOneWidget);
    expect(find.text('Sync (3)'), findsOneWidget);
    expect(find.text('Billing'), findsOneWidget);
    expect(find.text('Products'), findsOneWidget);
    expect(find.text('Credit Book'), findsOneWidget);
    expect(find.text('Reports'), findsOneWidget);

    // Open Settings Hub via top AppBar gear icon
    await tester.tap(find.byTooltip('Shop Settings'));
    await tester.pumpAndSettle();

    expect(find.text('Settings'), findsOneWidget);
    expect(find.text('owner@grocery.lk'), findsOneWidget);
    expect(find.text('Shop Profile'), findsOneWidget);
    expect(find.text('General & Printer'), findsOneWidget);
    expect(find.text('Security & Privacy'), findsOneWidget);
    expect(find.text('PIN OFF'), findsOneWidget);
    expect(find.text('Cloud Backup & Data'), findsOneWidget);
    expect(find.text('3 pending'), findsOneWidget);

    // 1. Navigate to Shop Profile -> Live Receipt Preview
    await tester.tap(find.text('Shop Profile'));
    await tester.pumpAndSettle();
    expect(find.text('Shop Information & Logo'), findsOneWidget);
    await tester.drag(find.byType(ListView).last, const Offset(0, -600));
    await tester.pumpAndSettle();
    expect(find.text('Live Receipt Preview'), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();

    // 2. Navigate to Security & Privacy
    await tester.tap(find.text('Security & Privacy'));
    await tester.pumpAndSettle();
    expect(find.text('Cashier Mode vs Owner Mode'), findsOneWidget);
    expect(find.text('Owner PIN & Auto-Lock'), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();

    // 3. Navigate to Cloud Backup & Data
    await tester.ensureVisible(find.text('Cloud Backup & Data'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Cloud Backup & Data'));
    await tester.pumpAndSettle();
    expect(find.text('Cloud Backup & Phone Restore'), findsOneWidget);
    expect(find.text('3 items waiting to backup'), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();

    // 4. Navigate to General & Printer and test live EN -> සිංහල switch!
    await tester.ensureVisible(find.text('General & Printer'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('General & Printer'));
    await tester.pumpAndSettle();
    expect(find.text('App Language'), findsOneWidget);
    expect(find.text('Thermal Paper Size'), findsOneWidget);
    expect(find.text('Auto-Print on Checkout'), findsOneWidget);

    await tester.tap(find.text('සිංහල'));
    await tester.pumpAndSettle();
    expect(find.text('App භාෂාව'), findsOneWidget);

    // Switch back to English before checking Sign Out
    await tester.tap(find.text('English'));
    await tester.pumpAndSettle();
    await tester.pageBack();
    await tester.pumpAndSettle();

    // 5. Scroll down on Settings Hub to verify Account Sign Out tile
    await tester.drag(find.byType(ListView).last, const Offset(0, -300));
    await tester.pumpAndSettle();
    expect(find.text('Sign Out'), findsOneWidget);
  });

  test('CartNotifier blocks quantities above available stock', () {
    final notifier = CartNotifier();

    // Out-of-stock item cannot be added
    expect(
      notifier.addItem(
        productId: 'p0',
        name: 'Out Item',
        unit: 'pcs',
        unitPrice: 100,
        costPrice: 80,
        maxStock: 0,
        qty: 1,
      ),
      isFalse,
    );

    // Can add up to maxStock (2 pcs)
    expect(
      notifier.addItem(
        productId: 'p1',
        name: 'Sugar',
        unit: 'pcs',
        unitPrice: 200,
        costPrice: 170,
        maxStock: 2,
        qty: 1,
      ),
      isTrue,
    );
    expect(
      notifier.addItem(
        productId: 'p1',
        name: 'Sugar',
        unit: 'pcs',
        unitPrice: 200,
        costPrice: 170,
        maxStock: 2,
        qty: 1,
      ),
      isTrue,
    );

    // 3rd unit is blocked
    expect(
      notifier.addItem(
        productId: 'p1',
        name: 'Sugar',
        unit: 'pcs',
        unitPrice: 200,
        costPrice: 170,
        maxStock: 2,
        qty: 1,
      ),
      isFalse,
    );
    expect(notifier.updateQty('p1', 3), isFalse);
    expect(notifier.state.qtyForProduct('p1'), 2);
  });

  test('ScaleBarcodeParser decodes valid EAN-13 weight barcodes', () {
    const payload12 = '200010100750';
    final check = ScaleBarcodeParser.computeEan13CheckDigit(payload12);
    final validCode = '$payload12$check';

    final parsed = ScaleBarcodeParser.parse(validCode);
    expect(parsed, isNotNull);
    expect(parsed!.prefix, '20');
    expect(parsed.pluCode, '00101');
    expect(parsed.pluCodeTrimmed, '101');
    expect(parsed.grams, 750);
    expect(parsed.quantityForUnit('kg'), closeTo(0.75, 1e-6));
    expect(parsed.quantityForUnit('g'), closeTo(750.0, 1e-6));

    // Rejects wrong check digit and non-scale barcodes
    final wrongCheck = (check + 1) % 10;
    expect(ScaleBarcodeParser.parse('$payload12$wrongCheck'), isNull);
    expect(ScaleBarcodeParser.parse('479100000101'), isNull);
  });

  testWidgets('WeightInputDialog By Amount (Rs.) calculates weight accurately',
      (WidgetTester tester) async {
    double? returnedQty;

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (context) => ElevatedButton(
              onPressed: () async {
                returnedQty = await showDialog<double>(
                  context: context,
                  builder: (_) => const WeightInputDialog(
                    productName: 'White Sugar',
                    unit: 'kg',
                    unitPrice: 200,
                    maxQty: 1.0,
                  ),
                );
              },
              child: const Text('Open'),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();

    // Switch to Amount (Rs.) mode
    await tester.tap(find.text('Amount (Rs.)'));
    await tester.pumpAndSettle();

    // Tap Rs. 100 quick chip -> 100 / 200 = 0.5 kg
    await tester.tap(find.text('Rs. 100'));
    await tester.pumpAndSettle();

    expect(find.text('0.5 kg'), findsOneWidget);

    await tester.tap(find.text('Add to Cart'));
    await tester.pumpAndSettle();

    expect(returnedQty, closeTo(0.5, 1e-6));
  });

  testWidgets('BillHistoryScreen renders empty state cleanly', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          salesHistoryProvider.overrideWith((ref) => Stream.value(const [])),
          customersListProvider.overrideWith((ref) => Stream.value(const [])),
        ],
        child: const MaterialApp(
          home: BillHistoryScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Bill History'), findsOneWidget);
    expect(find.text('0 Bills'), findsOneWidget);
    expect(find.text('No bills yet'), findsOneWidget);
  });

  test('OwnerPinNotifier sets, locks, auto-locks on timeout, and disables PIN',
      () async {
    SharedPreferences.setMockInitialValues({});
    final notifier = OwnerPinNotifier();

    expect(notifier.state.isEnabled, isFalse);
    expect(notifier.state.isLocked, isFalse);

    await notifier.setPin('1234');
    expect(notifier.state.isEnabled, isTrue);
    expect(notifier.state.isUnlocked, isTrue);
    expect(notifier.state.isLocked, isFalse);
    expect(notifier.state.autoLockSeconds, 30);

    // Backgrounded for 10s (< 30s default) -> stays unlocked
    final t0 = DateTime(2026, 1, 1, 10, 0, 0);
    notifier.lockIfTimedOut(t0, now: t0.add(const Duration(seconds: 10)));
    expect(notifier.state.isLocked, isFalse);

    // Backgrounded for 30s (>= 30s default) -> auto-locks!
    notifier.lockIfTimedOut(t0, now: t0.add(const Duration(seconds: 30)));
    expect(notifier.state.isLocked, isTrue);

    // Wrong PIN fails
    expect(notifier.unlockWithPin('9999'), isFalse);
    expect(notifier.state.isLocked, isTrue);

    // Correct PIN unlocks
    expect(notifier.unlockWithPin('1234'), isTrue);
    expect(notifier.state.isLocked, isFalse);

    // Immediately (0s) locks on any background return
    await notifier.setAutoLockSeconds(0);
    notifier.lockIfTimedOut(t0, now: t0);
    expect(notifier.state.isLocked, isTrue);

    await notifier.disablePin();
    expect(notifier.state.isEnabled, isFalse);
    expect(notifier.state.isLocked, isFalse);
  });

  testWidgets('AppLockScreen covers POS until correct 4-digit PIN is entered',
      (WidgetTester tester) async {
    SharedPreferences.setMockInitialValues({});
    final container = ProviderContainer(
      overrides: [
        currentAuthUserProvider.overrideWithValue(
          const AuthUserInfo(id: 'user-1', email: 'owner@grocery.lk'),
        ),
        productsListProvider.overrideWith((ref) => Stream.value(const [])),
        categoriesListProvider.overrideWith((ref) => Stream.value(const [])),
        customersListProvider.overrideWith((ref) => Stream.value(const [])),
        isOnlineProvider.overrideWithValue(true),
        syncStatusProvider.overrideWith(
          (ref) async => const SyncStatusInfo(pendingCount: 0),
        ),
        dailyReportProvider.overrideWith(
          (ref) async => const DailyReportData(
            totalSales: 0,
            totalProfit: 0,
            billCount: 0,
            totalCreditBalance: 0,
            lowStockProducts: [],
          ),
        ),
      ],
    );
    addTearDown(container.dispose);

    await container.read(ownerPinProvider.notifier).setPin('2580');
    container.read(ownerPinProvider.notifier).lock();

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const GroceryPosApp(),
      ),
    );
    await tester.pumpAndSettle();

    // Full-screen lock overlay is displayed
    expect(find.byType(AppLockScreen), findsOneWidget);
    expect(
      find.text('Enter your 4-digit PIN to unlock POS'),
      findsOneWidget,
    );

    // Enter 2580 on the lock keypad
    for (final digit in ['2', '5', '8', '0']) {
      await tester.tap(find.text(digit));
      await tester.pump();
    }
    await tester.pumpAndSettle();

    // Unlocked! Lock screen gone, POS visible
    expect(find.byType(AppLockScreen), findsNothing);
    expect(find.byType(NavigationBar), findsOneWidget);
  });

  test('Same shop re-login preserves local data, settings, and PIN', () async {
    SharedPreferences.setMockInitialValues({
      ShopSwitchNotifier.kLastUserId: 'shop-a',
      ShopSwitchNotifier.kLastUserEmail: 'shopa@grocery.lk',
      'shop_name': 'Shop A Mart',
    });
    final fakeSync = _FakeSyncService(totalLocalCount: 15, pendingCount: 4);
    final container = ProviderContainer(
      overrides: [
        syncServiceProvider.overrideWithValue(fakeSync),
      ],
    );
    addTearDown(container.dispose);

    await container.read(ownerPinProvider.notifier).setPin('1234');
    container.read(shopSwitchProvider.notifier).resetOnSignOut();

    await container.read(shopSwitchProvider.notifier).checkAccount(
          const AuthUserInfo(id: 'shop-a', email: 'shopa@grocery.lk'),
        );

    final state = container.read(shopSwitchProvider);
    expect(state.isVerifiedFor('shop-a'), isTrue);
    expect(fakeSync.clearCalled, isFalse);
    expect(fakeSync.restoreCalled, isFalse);
    expect(container.read(ownerPinProvider).isEnabled, isTrue);
  });

  test('Different shop with empty local DB auto-switches cleanly', () async {
    SharedPreferences.setMockInitialValues({
      ShopSwitchNotifier.kLastUserId: 'shop-a',
      ShopSwitchNotifier.kLastUserEmail: 'shopa@grocery.lk',
    });
    final fakeSync = _FakeSyncService(
      totalLocalCount: 0,
      pendingCount: 0,
      restoreResult: const SyncSummary(products: 5),
    );
    final container = ProviderContainer(
      overrides: [
        syncServiceProvider.overrideWithValue(fakeSync),
      ],
    );
    addTearDown(container.dispose);

    await container.read(shopSwitchProvider.notifier).checkAccount(
          const AuthUserInfo(id: 'shop-b', email: 'shopb@grocery.lk'),
        );

    final state = container.read(shopSwitchProvider);
    expect(state.isVerifiedFor('shop-b'), isTrue);
    expect(fakeSync.clearCalled, isTrue);
    expect(fakeSync.restoreCalled, isTrue);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString(ShopSwitchNotifier.kLastUserId), 'shop-b');
  });

  testWidgets('Different shop login warns on unsynced data then clears on confirm',
      (WidgetTester tester) async {
    SharedPreferences.setMockInitialValues({
      ShopSwitchNotifier.kLastUserId: 'shop-a',
      ShopSwitchNotifier.kLastUserEmail: 'shopa@grocery.lk',
      ShopSwitchNotifier.kPendingSignupShopName: 'Shop B Fresh',
      'shop_name': 'Shop A Old',
    });
    final fakeSync = _FakeSyncService(
      totalLocalCount: 12,
      pendingCount: 3,
      restoreResult: const SyncSummary(products: 4),
    );
    final container = ProviderContainer(
      overrides: [
        currentAuthUserProvider.overrideWithValue(
          const AuthUserInfo(id: 'shop-b', email: 'shopb@grocery.lk'),
        ),
        syncServiceProvider.overrideWithValue(fakeSync),
        productsListProvider.overrideWith((ref) => Stream.value(const [])),
        categoriesListProvider.overrideWith((ref) => Stream.value(const [])),
        customersListProvider.overrideWith((ref) => Stream.value(const [])),
        isOnlineProvider.overrideWithValue(true),
        syncStatusProvider.overrideWith(
          (ref) async => const SyncStatusInfo(pendingCount: 0),
        ),
        dailyReportProvider.overrideWith(
          (ref) async => const DailyReportData(
            totalSales: 0,
            totalProfit: 0,
            billCount: 0,
            totalCreditBalance: 0,
            lowStockProducts: [],
          ),
        ),
      ],
    );
    addTearDown(container.dispose);

    await container.read(ownerPinProvider.notifier).setPin('9999');
    container.read(ownerPinProvider.notifier).lock();
    container.read(cartProvider.notifier).addItem(
          productId: 'old-p1',
          name: 'Old Item',
          unit: 'pcs',
          unitPrice: 100,
          costPrice: 80,
          maxStock: 5,
        );

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const GroceryPosApp(),
      ),
    );
    await tester.pumpAndSettle();

    // Old shop's PIN lock must NOT block the ShopSwitchScreen warning!
    expect(find.byType(AppLockScreen), findsNothing);
    expect(find.byType(ShopSwitchScreen), findsOneWidget);
    expect(find.text('Different Shop Account!'), findsOneWidget);
    expect(find.text('shopa@grocery.lk'), findsOneWidget);
    expect(find.text('shopb@grocery.lk'), findsOneWidget);
    expect(find.textContaining('3 unsynced items'), findsOneWidget);

    // Tap Clear Old Data & Switch -> triggers final confirmation dialog
    await tester.ensureVisible(find.text('Clear Old Data & Switch'));
    await tester.tap(find.text('Clear Old Data & Switch'));
    await tester.pumpAndSettle();

    expect(find.text('Final Confirmation'), findsOneWidget);
    await tester.tap(find.text('Clear & Switch'));
    await tester.pumpAndSettle();

    // Old data cleared, cart cleared, old PIN disabled, new shop name kept!
    expect(fakeSync.clearCalled, isTrue);
    expect(fakeSync.restoreCalled, isTrue);
    expect(container.read(cartProvider).items, isEmpty);
    expect(container.read(ownerPinProvider).isEnabled, isFalse);
    expect(container.read(shopSettingsProvider).shopName, 'Shop B Fresh');
    expect(find.byType(ShopSwitchScreen), findsNothing);
    expect(find.byType(NavigationBar), findsOneWidget);

    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString(ShopSwitchNotifier.kLastUserId), 'shop-b');
    expect(prefs.getString(ShopSwitchNotifier.kLastUserEmail), 'shopb@grocery.lk');
  });

  testWidgets('WeightInputDialog kg mode supports 50g & 100g 1-tap spice chips',
      (WidgetTester tester) async {
    double? returnedQty;

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (context) => ElevatedButton(
              onPressed: () async {
                returnedQty = await showDialog<double>(
                  context: context,
                  builder: (_) => const WeightInputDialog(
                    productName: 'මිරිස්කුඩු (Loose)',
                    unit: 'kg',
                    unitPrice: 1700,
                    maxQty: 2.0,
                  ),
                );
              },
              child: const Text('Open'),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();

    expect(find.text('50g'), findsOneWidget);
    expect(find.text('100g'), findsOneWidget);
    expect(find.text('250g'), findsOneWidget);
    expect(find.text('500g'), findsOneWidget);

    await tester.tap(find.text('50g'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Add to Cart'));
    await tester.pumpAndSettle();

    expect(returnedQty, closeTo(0.05, 1e-6));
  });

  testWidgets('WeightInputDialog Max (Rs.) chip floors cleanly without stock error',
      (WidgetTester tester) async {
    double? returnedQty;

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (context) => ElevatedButton(
              onPressed: () async {
                returnedQty = await showDialog<double>(
                  context: context,
                  builder: (_) => const WeightInputDialog(
                    productName: 'Loose Spice',
                    unit: 'kg',
                    unitPrice: 333.33,
                    maxQty: 0.333, // 0.333 * 333.33 = 110.99889 -> rounds up to 111.00 if unfloored!
                  ),
                );
              },
              child: const Text('Open'),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Amount (Rs.)'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Max (110.99)'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Add to Cart'));
    await tester.pumpAndSettle();

    expect(returnedQty, isNotNull);
    expect(returnedQty!, lessThanOrEqualTo(0.333 + 1e-9));
  });

  test('AddEditProductScreen pack size helpers format and advance sizes cleanly',
      () {
    expect(
      AddEditProductScreen.applyPackSize('Wijaya මිරිස්කුඩු', '50g'),
      'Wijaya මිරිස්කුඩු 50g',
    );
    expect(
      AddEditProductScreen.applyPackSize('Wijaya මිරිස්කුඩු 50g', '100g'),
      'Wijaya මිරිස්කුඩු 100g',
    );
    expect(
      AddEditProductScreen.suggestNextPackSize('Wijaya මිරිස්කුඩු 50g'),
      'Wijaya මිරිස්කුඩු 100g',
    );
    expect(
      AddEditProductScreen.suggestNextPackSize('Wijaya මිරිස්කුඩු 100g'),
      'Wijaya මිරිස්කුඩු 250g',
    );
    expect(
      AddEditProductScreen.suggestNextPackSize('Wijaya මිරිස්කුඩු 250g'),
      'Wijaya මිරිස්කුඩු 500g',
    );
    expect(
      AddEditProductScreen.suggestNextPackSize('Wijaya මිරිස්කුඩු 500g'),
      'Wijaya මිරිස්කුඩු 1kg',
    );
  });

  testWidgets('AddEditProductScreen shows quick pack sizes and pre-fills barcode',
      (WidgetTester tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          categoriesListProvider.overrideWith((ref) => Stream.value(const [])),
        ],
        child: const MaterialApp(
          home: AddEditProductScreen(initialBarcode: '479100000999'),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('479100000999'), findsOneWidget);
    expect(find.text('50g'), findsOneWidget);
    expect(find.text('100g'), findsOneWidget);
    expect(find.text('250g'), findsOneWidget);
    expect(find.text('500g'), findsOneWidget);
    expect(find.text('Category'), findsOneWidget);

    await tester.enterText(
      find.widgetWithText(TextFormField, 'Product Name'),
      'Wijaya තුනපහ',
    );
    await tester.tap(find.text('100g'));
    await tester.pumpAndSettle();

    expect(find.text('Wijaya තුනපහ 100g'), findsOneWidget);
  });

  test('AppLanguageNotifier defaults to English and persists Sinhala selection',
      () async {
    SharedPreferences.setMockInitialValues({});
    final notifier = AppLanguageNotifier();
    expect(notifier.state, AppLanguage.en);

    await notifier.setLanguage(AppLanguage.si);
    expect(notifier.state, AppLanguage.si);

    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString(AppLanguageNotifier.kAppLanguage), 'si');

    final reloaded = AppLanguageNotifier();
    await reloaded.load();
    expect(reloaded.state, AppLanguage.si);
  });

  test('isOnlineProvider reflects ConnectivityResult accurately', () {
    final loadingContainer = ProviderContainer(
      overrides: [
        connectivityStreamProvider.overrideWithValue(const AsyncLoading()),
      ],
    );
    addTearDown(loadingContainer.dispose);
    expect(loadingContainer.read(isOnlineProvider), isTrue);

    final onlineContainer = ProviderContainer(
      overrides: [
        connectivityStreamProvider.overrideWithValue(
          const AsyncData([ConnectivityResult.wifi]),
        ),
      ],
    );
    addTearDown(onlineContainer.dispose);
    expect(onlineContainer.read(isOnlineProvider), isTrue);

    final offlineContainer = ProviderContainer(
      overrides: [
        connectivityStreamProvider.overrideWithValue(
          const AsyncData([ConnectivityResult.none]),
        ),
      ],
    );
    addTearDown(offlineContainer.dispose);
    expect(offlineContainer.read(isOnlineProvider), isFalse);
  });

  testWidgets('ForgotPasswordScreen sends 6-digit OTP and resets password',
      (WidgetTester tester) async {
    final fakeAuth = _FakeAuthService();

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          currentAuthUserProvider.overrideWithValue(null),
          authServiceProvider.overrideWithValue(fakeAuth),
        ],
        child: const GroceryPosApp(),
      ),
    );
    await tester.pumpAndSettle();

    await tester.enterText(
      find.widgetWithText(TextFormField, 'Email Address'),
      'shop@grocery.lk',
    );
    await tester.tap(find.text('Forgot Password?'));
    await tester.pumpAndSettle();

    expect(find.byType(ForgotPasswordScreen), findsOneWidget);
    expect(find.text('shop@grocery.lk'), findsOneWidget);

    await tester.tap(find.text('Send Reset Code'));
    await tester.pumpAndSettle();

    expect(fakeAuth.resetSentEmail, 'shop@grocery.lk');
    expect(find.text('Enter Reset Code & New Password'), findsOneWidget);

    await tester.enterText(
      find.widgetWithText(TextFormField, 'Reset Code (OTP)'),
      '12345678',
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, 'New Password'),
      'newPass123',
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Confirm New Password'),
      'newPass123',
    );

    await tester.ensureVisible(find.widgetWithText(FilledButton, 'Reset Password'));
    await tester.tap(find.widgetWithText(FilledButton, 'Reset Password'));
    await tester.pumpAndSettle();

    expect(fakeAuth.verifiedEmail, 'shop@grocery.lk');
    expect(fakeAuth.verifiedOtp, '12345678');
    expect(fakeAuth.updatedPassword, 'newPass123');
  });

  testWidgets('GroceryPosApp opens Set New Password screen on password recovery link',
      (WidgetTester tester) async {
    final fakeAuth = _FakeAuthService();
    final container = ProviderContainer(
      overrides: [
        currentAuthUserProvider.overrideWithValue(
          const AuthUserInfo(id: 'user-1', email: 'owner@grocery.lk'),
        ),
        authServiceProvider.overrideWithValue(fakeAuth),
        productsListProvider.overrideWith((ref) => Stream.value(const [])),
        categoriesListProvider.overrideWith((ref) => Stream.value(const [])),
        customersListProvider.overrideWith((ref) => Stream.value(const [])),
        isOnlineProvider.overrideWithValue(true),
        syncStatusProvider.overrideWith(
          (ref) async => const SyncStatusInfo(pendingCount: 0),
        ),
      ],
    );
    addTearDown(container.dispose);

    container.read(passwordRecoveryProvider.notifier).startRecovery();

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const GroceryPosApp(),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Set New Password'), findsOneWidget);
    expect(find.text('Create a New Password'), findsOneWidget);

    await tester.enterText(
      find.widgetWithText(TextFormField, 'New Password'),
      'secure456',
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Confirm New Password'),
      'secure456',
    );
    await tester.tap(find.text('Update Password'));
    await tester.pumpAndSettle();

    expect(fakeAuth.updatedPassword, 'secure456');
    expect(container.read(passwordRecoveryProvider), isFalse);
  });

  test('WhatsAppHelper normalizes Sri Lankan phone numbers and formats reminders',
      () {
    expect(WhatsAppHelper.normalizePhone('077 123 4567'), '94771234567');
    expect(WhatsAppHelper.normalizePhone('+94 71-234-5678'), '94712345678');
    expect(WhatsAppHelper.normalizePhone('771234567'), '94771234567');
    expect(WhatsAppHelper.normalizePhone('0094771234567'), '94771234567');
    expect(WhatsAppHelper.normalizePhone('123'), isNull);

    final enMsg = WhatsAppHelper.buildCreditReminderMessage(
      shopName: 'Perera Grocery',
      shopPhone: '0771112222',
      customerName: 'Nimal',
      balanceDue: 1500,
      isSinhala: false,
    );
    expect(enMsg, contains('Perera Grocery'));
    expect(enMsg, contains('Nimal'));
    expect(enMsg, contains('1,500.00'));

    final siMsg = WhatsAppHelper.buildCreditReminderMessage(
      shopName: 'Perera Grocery',
      customerName: 'Nimal',
      balanceDue: 1500,
      isSinhala: true,
    );
    expect(siMsg, contains('ආයුබෝවන් Nimal'));
    expect(siMsg, contains('1,500.00'));

    final uri = WhatsAppHelper.buildWhatsAppUri(
      phone: '077 123 4567',
      message: 'Hello',
    );
    expect(uri.toString(), 'https://wa.me/94771234567?text=Hello');
  });

  testWidgets('RecordPaymentDialog blocks overpayment above balance due',
      (WidgetTester tester) async {
    CreditPaymentInput? returned;
    final customer = Customer(
      id: 'c1',
      name: 'Kamal',
      phone: '0771234567',
      creditBalance: 500,
      createdAt: DateTime(2026, 1, 1),
      isSynced: true,
    );

    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (context) => ElevatedButton(
                onPressed: () async {
                  returned = await RecordPaymentDialog.show(
                    context,
                    customer: customer,
                  );
                },
                child: const Text('Pay'),
              ),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Pay'));
    await tester.pumpAndSettle();

    // Entering Rs. 800 when due is Rs. 500 shows error & disables confirm
    await tester.enterText(
      find.widgetWithText(TextField, 'Paid Amount'),
      '800',
    );
    await tester.pumpAndSettle();
    expect(find.textContaining('Cannot exceed balance due'), findsOneWidget);

    // Tap Full Amount chip -> sets 500 and allows submit
    await tester.tap(find.text('Full Amount'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Confirm Payment'));
    await tester.pumpAndSettle();

    expect(returned, isNotNull);
    expect(returned!.amount, 500);
  });

  testWidgets('CustomerDetailScreen displays credit bills, payments, and filters',
      (WidgetTester tester) async {
    final customer = Customer(
      id: 'c1',
      name: 'Nimal Perera',
      phone: '077 987 6543',
      creditBalance: 1200,
      createdAt: DateTime(2026, 1, 15),
      isSynced: true,
    );
    final sale = Sale(
      id: 's1',
      billNumber: 'POS1-20261225-AA11',
      customerId: 'c1',
      subtotal: 2000,
      discount: 0,
      totalAmount: 2000,
      paidAmount: 0,
      paymentMethod: 'credit',
      status: 'completed',
      createdAt: DateTime(2026, 12, 20, 10, 30),
      isSynced: true,
    );
    final payment = CreditPayment(
      id: 'cp1',
      customerId: 'c1',
      amount: 800,
      note: 'Cash part payment',
      createdAt: DateTime(2026, 12, 22, 14, 15),
      isSynced: true,
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          customerByIdProvider('c1')
              .overrideWith((ref) => Stream.value(customer)),
          customerCreditSalesProvider('c1')
              .overrideWith((ref) => Stream.value([sale])),
          customerPaymentsProvider('c1')
              .overrideWith((ref) => Stream.value([payment])),
        ],
        child: MaterialApp(
          home: CustomerDetailScreen(
            customerId: 'c1',
            initialCustomer: customer,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Customer Statement'), findsOneWidget);
    expect(find.text('Nimal Perera'), findsOneWidget);
    expect(find.text('Rs. 1,200.00'), findsOneWidget);
    expect(find.text('WhatsApp'), findsOneWidget);
    expect(find.text('Record Payment'), findsOneWidget);

    // Scroll down to see both bill & payment rows
    await tester.drag(find.byType(ListView).first, const Offset(0, -300));
    await tester.pumpAndSettle();
    expect(find.textContaining('POS1-20261225-AA11'), findsOneWidget);
    expect(find.text('Payment Received'), findsOneWidget);
    expect(find.text('Cash part payment'), findsOneWidget);
  });

  testWidgets('BillHistoryScreen displays VOIDED badge and excludes voided from total',
      (WidgetTester tester) async {
    final completedSale = Sale(
      id: 's-ok',
      billNumber: 'POS1-20261225-0001',
      customerId: null,
      subtotal: 500,
      discount: 0,
      totalAmount: 500,
      paidAmount: 500,
      paymentMethod: 'cash',
      status: 'completed',
      createdAt: DateTime(2026, 12, 25, 9, 0),
      isSynced: true,
    );
    final voidedSale = Sale(
      id: 's-void',
      billNumber: 'POS1-20261225-0002',
      customerId: null,
      subtotal: 1200,
      discount: 0,
      totalAmount: 1200,
      paidAmount: 1200,
      paymentMethod: 'cash',
      status: 'voided',
      createdAt: DateTime(2026, 12, 25, 10, 0),
      isSynced: true,
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          salesHistoryProvider.overrideWith(
            (ref) => Stream.value([voidedSale, completedSale]),
          ),
          customersListProvider.overrideWith((ref) => Stream.value(const [])),
        ],
        child: const MaterialApp(
          home: BillHistoryScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // Total excludes voided Rs. 1,200 and only sums completed Rs. 500
    expect(find.text('VOIDED'), findsOneWidget);
    expect(find.text('CASH'), findsOneWidget);
    expect(find.text('Rs. 500.00'), findsAtLeastNWidgets(2));

    // Scroll horizontal filter bar to reveal Voided chip, then tap Voided filter
    await tester.drag(find.byType(ListView).first, const Offset(-300, 0));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Voided'));
    await tester.pumpAndSettle();
    expect(find.text('1 Bills'), findsOneWidget);
    expect(find.text('POS1-20261225-0002'), findsOneWidget);
    expect(find.text('POS1-20261225-0001'), findsNothing);
  });

  testWidgets('BillReceiptDialog shows Void button for completed bills and hides it for voided bills',
      (WidgetTester tester) async {
    var voidCalled = false;

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (context) => Column(
              children: [
                ElevatedButton(
                  onPressed: () {
                    showDialog<void>(
                      context: context,
                      builder: (_) => BillReceiptDialog(
                        shopSettings: const ShopSettings(),
                        billNumber: 'POS1-20261225-1111',
                        createdAt: DateTime(2026, 12, 25, 11, 0),
                        items: const [
                          CartItem(
                            productId: 'p1',
                            name: 'Sugar',
                            unit: 'kg',
                            unitPrice: 250,
                            costPrice: 200,
                            qty: 1,
                          ),
                        ],
                        subtotal: 250,
                        discount: 0,
                        totalAmount: 250,
                        paidAmount: 250,
                        paymentMethod: 'cash',
                        isHistoryView: true,
                        status: 'completed',
                        onVoidBill: () async {
                          voidCalled = true;
                          return true;
                        },
                      ),
                    );
                  },
                  child: const Text('Open Completed'),
                ),
                ElevatedButton(
                  onPressed: () {
                    showDialog<void>(
                      context: context,
                      builder: (_) => BillReceiptDialog(
                        shopSettings: const ShopSettings(),
                        billNumber: 'POS1-20261225-2222',
                        createdAt: DateTime(2026, 12, 25, 11, 30),
                        items: const [],
                        subtotal: 250,
                        discount: 0,
                        totalAmount: 250,
                        paidAmount: 250,
                        paymentMethod: 'cash',
                        isHistoryView: true,
                        status: 'voided',
                      ),
                    );
                  },
                  child: const Text('Open Voided'),
                ),
              ],
            ),
          ),
        ),
      ),
    );

    // Completed bill shows Void / Refund Bill button
    await tester.tap(find.text('Open Completed'));
    await tester.pumpAndSettle();
    expect(find.text('Void / Refund Bill'), findsOneWidget);
    await tester.tap(find.text('Void / Refund Bill'));
    await tester.pumpAndSettle();
    expect(voidCalled, isTrue);

    // Voided bill shows VOIDED / REFUNDED banner and no Void button
    await tester.tap(find.text('Open Voided'));
    await tester.pumpAndSettle();
    expect(find.text('VOIDED / REFUNDED'), findsOneWidget);
    expect(find.text('Void / Refund Bill'), findsNothing);
  });

  test('ReportFilterState and Cash Drawer math compute periods & summaries accurately',
      () {
    final now = DateTime(2026, 12, 25, 15, 30);

    final today = ReportFilterState.forPeriod(ReportPeriod.today, now: now);
    expect(today.startDate, DateTime(2026, 12, 25));
    expect(today.endDate, DateTime(2026, 12, 26));

    final week = ReportFilterState.forPeriod(ReportPeriod.week, now: now);
    expect(week.startDate, DateTime(2026, 12, 19));
    expect(week.endDate, DateTime(2026, 12, 26));

    final month = ReportFilterState.forPeriod(ReportPeriod.month, now: now);
    expect(month.startDate, DateTime(2026, 12, 1));
    expect(month.endDate, DateTime(2026, 12, 26));

    const data = DailyReportData(
      totalSales: 15000,
      totalProfit: 2800,
      billCount: 12,
      totalCreditBalance: 4500,
      lowStockProducts: [],
      cashSales: 10000,
      creditSales: 5000,
      creditCollections: 2500,
      totalDiscounts: 300,
    );
    expect(data.cashInDrawer, 12500);

    final enSummary = WhatsAppHelper.buildReportSummaryMessage(
      shopName: 'Perera Grocery',
      periodLabel: '25 Dec 2026',
      totalSales: data.totalSales,
      billCount: data.billCount,
      cashSales: data.cashSales,
      creditCollections: data.creditCollections,
      creditSales: data.creditSales,
      totalProfit: data.totalProfit,
      totalDiscounts: data.totalDiscounts,
      totalCreditDue: data.totalCreditBalance,
      lowStockCount: 0,
      topItems: const [(name: 'Samba Rice', qtyText: '10 kg', revenue: 2450)],
      isSinhala: false,
    );
    expect(enSummary, contains('Expected Cash in Drawer: Rs. 12,500.00'));
    expect(enSummary, contains('Samba Rice'));

    final siSummary = WhatsAppHelper.buildReportSummaryMessage(
      shopName: 'Perera Grocery',
      periodLabel: '25 Dec 2026',
      totalSales: data.totalSales,
      billCount: data.billCount,
      cashSales: data.cashSales,
      creditCollections: data.creditCollections,
      creditSales: data.creditSales,
      totalProfit: data.totalProfit,
      totalDiscounts: data.totalDiscounts,
      totalCreditDue: data.totalCreditBalance,
      lowStockCount: 1,
      topItems: const [],
      isSinhala: true,
    );
    expect(siSummary, contains('අතේ තියෙන්න ඕන මුදල: Rs. 12,500.00'));
  });

  testWidgets('DailyReportScreen renders Period pills, Cash Drawer, and Top Selling items',
      (WidgetTester tester) async {
    const sampleReport = DailyReportData(
      totalSales: 12000,
      totalProfit: 2200,
      billCount: 8,
      totalCreditBalance: 3000,
      lowStockProducts: [],
      cashSales: 8500,
      creditSales: 3500,
      creditCollections: 1500,
      totalDiscounts: 200,
      topProducts: [
        TopProductSummary(
          productKey: 'p1',
          productName: 'Samba Rice',
          unit: 'kg',
          qtySold: 20,
          totalRevenue: 4900,
          totalProfit: 600,
        ),
        TopProductSummary(
          productKey: 'p2',
          productName: 'Wijaya Chili Powder 100g',
          unit: 'pcs',
          qtySold: 12,
          totalRevenue: 3480,
          totalProfit: 540,
        ),
      ],
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          dailyReportProvider.overrideWith((ref) async => sampleReport),
        ],
        child: const MaterialApp(
          home: DailyReportScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Today'), findsOneWidget);
    expect(find.text('7 Days'), findsOneWidget);
    expect(find.text('This Month'), findsOneWidget);
    expect(find.text('Custom'), findsOneWidget);

    expect(find.text('Cash Drawer Summary'), findsOneWidget);
    expect(find.text('Expected Cash in Drawer'), findsOneWidget);
    expect(find.text('Rs. 10,000.00'), findsOneWidget);

    await tester.drag(find.byType(ListView).last, const Offset(0, -500));
    await tester.pumpAndSettle();
    expect(find.text('Top Selling Products'), findsOneWidget);
    expect(find.text('Samba Rice'), findsOneWidget);
    expect(find.text('Wijaya Chili Powder 100g'), findsOneWidget);
  });

  testWidgets('BillReceiptDialog renders Partial Credit due and Card/LankaQR balance accurately',
      (WidgetTester tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (context) => Column(
              children: [
                ElevatedButton(
                  onPressed: () {
                    showDialog<void>(
                      context: context,
                      builder: (_) => BillReceiptDialog(
                        shopSettings: const ShopSettings(),
                        billNumber: 'POS1-20261225-PART',
                        createdAt: DateTime(2026, 12, 25, 12, 0),
                        items: const [],
                        subtotal: 1500,
                        discount: 0,
                        totalAmount: 1500,
                        paidAmount: 1000,
                        paymentMethod: 'credit',
                        customerName: 'Nimal',
                      ),
                    );
                  },
                  child: const Text('Partial Credit'),
                ),
                ElevatedButton(
                  onPressed: () {
                    showDialog<void>(
                      context: context,
                      builder: (_) => BillReceiptDialog(
                        shopSettings: const ShopSettings(),
                        billNumber: 'POS1-20261225-QR01',
                        createdAt: DateTime(2026, 12, 25, 12, 15),
                        items: const [],
                        subtotal: 850,
                        discount: 0,
                        totalAmount: 850,
                        paidAmount: 850,
                        paymentMethod: 'qr',
                      ),
                    );
                  },
                  child: const Text('LankaQR'),
                ),
              ],
            ),
          ),
        ),
      ),
    );

    // Partial credit: Rs. 1,500 bill with Rs. 1,000 upfront -> Due Rs. 500.00!
    await tester.tap(find.text('Partial Credit'));
    await tester.pumpAndSettle();
    expect(find.text('Partial Credit (අර්ධ ණය)'), findsOneWidget);
    expect(find.text('Due (Credit)'), findsOneWidget);
    expect(find.text('Rs. 1,000.00'), findsOneWidget);
    expect(find.text('Rs. 500.00'), findsOneWidget);
    await tester.tap(find.text('Done'));
    await tester.pumpAndSettle();

    // LankaQR: paid in full -> Balance Rs. 0.00 (NOT Due!)
    await tester.tap(find.text('LankaQR'));
    await tester.pumpAndSettle();
    expect(find.text('LankaQR Payment'), findsOneWidget);
    expect(find.text('Balance'), findsOneWidget);
    expect(find.text('Rs. 0.00'), findsOneWidget);
    expect(find.text('Due (Credit)'), findsNothing);
  });

  testWidgets('BillHistoryScreen filters Card, LankaQR, and Partial Credit bills',
      (WidgetTester tester) async {
    final cardSale = Sale(
      id: 's-card',
      billNumber: 'POS1-CARD-01',
      customerId: null,
      subtotal: 1200,
      discount: 0,
      totalAmount: 1200,
      paidAmount: 1200,
      paymentMethod: 'card',
      status: 'completed',
      createdAt: DateTime(2026, 12, 25, 10, 0),
      isSynced: true,
    );
    final qrSale = Sale(
      id: 's-qr',
      billNumber: 'POS1-QR-01',
      customerId: null,
      subtotal: 750,
      discount: 0,
      totalAmount: 750,
      paidAmount: 750,
      paymentMethod: 'qr',
      status: 'completed',
      createdAt: DateTime(2026, 12, 25, 11, 0),
      isSynced: true,
    );
    final partialSale = Sale(
      id: 's-part',
      billNumber: 'POS1-PART-01',
      customerId: 'c1',
      subtotal: 1500,
      discount: 0,
      totalAmount: 1500,
      paidAmount: 1000,
      paymentMethod: 'credit',
      status: 'completed',
      createdAt: DateTime(2026, 12, 25, 12, 0),
      isSynced: true,
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          salesHistoryProvider.overrideWith(
            (ref) => Stream.value([partialSale, qrSale, cardSale]),
          ),
          customersListProvider.overrideWith((ref) => Stream.value(const [])),
        ],
        child: const MaterialApp(
          home: BillHistoryScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('CARD'), findsOneWidget);
    expect(find.text('LANKAQR'), findsOneWidget);
    expect(find.text('PARTIAL'), findsOneWidget);

    await tester.tap(find.text('LankaQR'));
    await tester.pumpAndSettle();
    expect(find.text('1 Bills'), findsOneWidget);
    expect(find.text('POS1-QR-01'), findsOneWidget);
    expect(find.text('POS1-CARD-01'), findsNothing);
  });

  test('HeldBillsNotifier parks carts and CartNotifier restores them cleanly',
      () {
    final heldNotifier = HeldBillsNotifier();
    final cartNotifier = CartNotifier();

    cartNotifier.addItem(
      productId: 'p1',
      name: 'Sugar',
      unit: 'kg',
      unitPrice: 270,
      costPrice: 240,
      maxStock: 10,
      qty: 2,
    );
    cartNotifier.setDiscount(40);

    final held = heldNotifier.holdCart(cartNotifier.state, note: 'Uncle Nimal');
    expect(held, isNotNull);
    expect(held!.label, 'Uncle Nimal');
    expect(held.totalAmount, 500);
    expect(heldNotifier.state.length, 1);

    // Clear active cart for next customer
    cartNotifier.clearCart();
    expect(cartNotifier.state.items, isEmpty);

    // Resume held bill
    cartNotifier.restoreFromHeldBill(
      items: held.items,
      discount: held.discount,
    );
    heldNotifier.removeHeldBill(held.id);

    expect(heldNotifier.state, isEmpty);
    expect(cartNotifier.state.items.length, 1);
    expect(cartNotifier.state.discount, 40);
    expect(cartNotifier.state.totalAmount, 500);
  });

  testWidgets('HeldBillsBottomSheet resumes a parked bill into the active cart',
      (WidgetTester tester) async {
    final container = ProviderContainer(
      overrides: [
        productsListProvider.overrideWith((ref) => Stream.value(const [])),
      ],
    );
    addTearDown(container.dispose);

    container.read(cartProvider.notifier).addItem(
          productId: 'p1',
          name: 'Samba Rice',
          unit: 'kg',
          unitPrice: 250,
          costPrice: 215,
          maxStock: 20,
          qty: 2,
        );
    final held = container
        .read(heldBillsProvider.notifier)
        .holdCart(container.read(cartProvider), note: 'Customer #1');
    container.read(cartProvider.notifier).clearCart();
    expect(held, isNotNull);

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (context) => ElevatedButton(
                onPressed: () {
                  showModalBottomSheet<void>(
                    context: context,
                    isScrollControlled: true,
                    builder: (_) => const HeldBillsBottomSheet(),
                  );
                },
                child: const Text('Open Held'),
              ),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Open Held'));
    await tester.pumpAndSettle();

    expect(find.text('Held Bills'), findsOneWidget);
    expect(find.text('Customer #1'), findsOneWidget);
    expect(find.text('Rs. 500.00'), findsOneWidget);

    await tester.tap(find.text('Resume Bill'));
    await tester.pumpAndSettle();

    expect(container.read(heldBillsProvider), isEmpty);
    expect(container.read(cartProvider).items.length, 1);
    expect(container.read(cartProvider).totalAmount, 500);
  });

  test('OwnerPinNotifier Cashier Mode restricts staff without full-screen lock',
      () async {
    SharedPreferences.setMockInitialValues({});
    final notifier = OwnerPinNotifier();

    await notifier.setPin('1234');
    await notifier.setCashierMode(true);
    await notifier.setAutoLockSeconds(30);

    // Owner stays unlocked right after enabling in Security Settings
    expect(notifier.state.isEnabled, isTrue);
    expect(notifier.state.cashierModeEnabled, isTrue);
    expect(notifier.state.isLocked, isFalse);
    expect(notifier.state.isCashierRestricted, isFalse);
    expect(notifier.state.isOwnerUnlockedInCashierMode, isTrue);

    // Switching to Cashier Mode restricts owner areas without blocking app open
    notifier.lock();
    expect(notifier.state.isLocked, isFalse);
    expect(notifier.state.isCashierRestricted, isTrue);

    // Wrong PIN stays in Cashier Mode
    expect(notifier.unlockWithPin('9999'), isFalse);
    expect(notifier.state.isCashierRestricted, isTrue);

    // Correct PIN unlocks Owner Mode
    expect(notifier.unlockWithPin('1234'), isTrue);
    expect(notifier.state.isCashierRestricted, isFalse);
    expect(notifier.state.isOwnerUnlockedInCashierMode, isTrue);

    // Background timeout drops Owner Mode back into Cashier Mode
    final bgAt = DateTime(2026, 12, 25, 10, 0, 0);
    expect(
      notifier.lockIfTimedOut(bgAt, now: bgAt.add(const Duration(seconds: 31))),
      isTrue,
    );
    expect(notifier.state.isCashierRestricted, isTrue);
    expect(notifier.state.isLocked, isFalse);

    // Disabling PIN clears Cashier Mode too
    await notifier.disablePin();
    expect(notifier.state.isEnabled, isFalse);
    expect(notifier.state.cashierModeEnabled, isFalse);
    expect(notifier.state.isCashierRestricted, isFalse);
  });

  testWidgets(
      'Cashier Mode hides product profit and add/edit actions until Owner PIN unlocked',
      (WidgetTester tester) async {
    SharedPreferences.setMockInitialValues({});
    final sampleProduct = Product(
      id: 'p1',
      categoryId: null,
      name: 'Samba Rice',
      barcode: '12345',
      unit: 'kg',
      costPrice: 200,
      sellingPrice: 260,
      stockQty: 25,
      lowStockAlert: 5,
      isActive: true,
      updatedAt: DateTime(2026, 12, 25),
      isSynced: true,
    );

    final container = ProviderContainer(
      overrides: [
        productsListProvider.overrideWith((ref) => Stream.value([sampleProduct])),
        categoriesListProvider.overrideWith((ref) => Stream.value(const [])),
      ],
    );
    addTearDown(container.dispose);

    await container.read(ownerPinProvider.notifier).setPin('1234');
    await container.read(ownerPinProvider.notifier).setCashierMode(true);
    container.read(ownerPinProvider.notifier).lock();

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const MaterialApp(
          home: ProductsScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // Cashier sees product name & selling price, NOT profit or Add Product FAB
    expect(find.text('Samba Rice'), findsOneWidget);
    expect(find.text('Rs. 260.00 / kg'), findsOneWidget);
    expect(find.textContaining('+Rs. 60.00'), findsNothing);
    expect(find.text('Add Product'), findsNothing);
    expect(find.text('Cashier'), findsOneWidget);

    // Unlocking Owner Mode reveals profit & Add Product FAB
    container.read(ownerPinProvider.notifier).unlockWithPin('1234');
    await tester.pumpAndSettle();

    expect(find.textContaining('+Rs. 60.00'), findsOneWidget);
    expect(find.text('Add Product'), findsOneWidget);
    expect(find.text('Owner'), findsOneWidget);
  });

  testWidgets(
      'Cashier Mode locks DailyReportScreen and SettingsScreen behind Owner PIN',
      (WidgetTester tester) async {
    SharedPreferences.setMockInitialValues({});
    const sampleReport = DailyReportData(
      totalSales: 5000,
      totalProfit: 1000,
      billCount: 4,
      totalCreditBalance: 500,
      lowStockProducts: [],
      cashSales: 4500,
      creditSales: 500,
      creditCollections: 0,
      totalDiscounts: 0,
    );

    final container = ProviderContainer(
      overrides: [
        dailyReportProvider.overrideWith((ref) async => sampleReport),
        currentAuthUserProvider.overrideWithValue(null),
        isOnlineProvider.overrideWithValue(true),
        syncStatusProvider.overrideWith(
          (ref) async => const SyncStatusInfo(pendingCount: 0),
        ),
      ],
    );
    addTearDown(container.dispose);

    await container.read(ownerPinProvider.notifier).setPin('1234');
    await container.read(ownerPinProvider.notifier).setCashierMode(true);
    container.read(ownerPinProvider.notifier).lock();

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const MaterialApp(
          home: DailyReportScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // Reports blocked in Cashier Mode
    expect(find.text('Owner Access Only'), findsOneWidget);
    expect(find.text('Cashier Mode Active'), findsOneWidget);
    expect(find.text('Cash Drawer Summary'), findsNothing);

    // Tap Enter Owner PIN and enter 1-2-3-4 via keypad
    await tester.tap(find.text('Enter Owner PIN'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('1'));
    await tester.tap(find.text('2'));
    await tester.tap(find.text('3'));
    await tester.tap(find.text('4'));
    await tester.pumpAndSettle();

    // Reports unlocked!
    expect(find.text('Cash Drawer Summary'), findsOneWidget);

    // Locking back to Cashier Mode also gates SettingsScreen
    container.read(ownerPinProvider.notifier).lock();
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const MaterialApp(
          home: SettingsScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Owner Access Only'), findsOneWidget);
    expect(find.text('SHOP & GENERAL'), findsNothing);
  });

  test('StaffCashiersNotifier & SaleCashierLogNotifier manage multiple cashiers and PINs',
      () async {
    SharedPreferences.setMockInitialValues({});
    final container = ProviderContainer();
    addTearDown(container.dispose);

    final ownerNotifier = container.read(ownerPinProvider.notifier);
    final staffNotifier = container.read(staffCashiersProvider.notifier);
    final logNotifier = container.read(saleCashierLogProvider.notifier);

    await ownerNotifier.setPin('1234');
    await ownerNotifier.setCashierMode(true);

    // Add two cashiers with separate PINs
    final kasun = await staffNotifier.addCashier(name: 'Kasun', pin: '2222');
    final nimali = await staffNotifier.addCashier(name: 'Nimali', pin: '3333');

    expect(container.read(staffCashiersProvider).cashiers.length, 2);
    expect(container.read(staffCashiersProvider).activeCashier?.name, 'Kasun');
    expect(staffNotifier.isPinUsedByOtherCashier('2222'), isTrue);
    expect(staffNotifier.isPinUsedByOtherCashier('9999'), isFalse);

    // Owner is still unlocked -> activeOperatorName is Owner
    expect(container.read(activeOperatorNameProvider), 'Owner');

    // Switch to Cashier Mode -> activeOperatorName becomes Kasun
    ownerNotifier.lock();
    expect(container.read(activeOperatorNameProvider), 'Kasun');

    // Switch to Nimali with wrong PIN fails, right PIN succeeds
    expect(await staffNotifier.verifyAndSelectCashier(nimali.id, '0000'), isFalse);
    expect(container.read(activeOperatorNameProvider), 'Kasun');

    expect(await staffNotifier.verifyAndSelectCashier(nimali.id, '3333'), isTrue);
    expect(container.read(activeOperatorNameProvider), 'Nimali');

    // Record sale attribution
    await logNotifier.recordSaleCashier('sale-1', 'Kasun');
    await logNotifier.recordSaleCashier('sale-2', 'Nimali');
    expect(container.read(saleCashierLogProvider)['sale-1'], 'Kasun');
    expect(container.read(saleCashierLogProvider)['sale-2'], 'Nimali');

    // Disabling active cashier clears active selection cleanly
    await staffNotifier.updateCashier(id: nimali.id, isActive: false);
    expect(container.read(staffCashiersProvider).activeCashier, isNull);
    expect(container.read(activeOperatorNameProvider), 'Cashier');

    // Deleting cashier removes from list
    await staffNotifier.deleteCashier(kasun.id);
    expect(container.read(staffCashiersProvider).cashiers.length, 1);
  });

  testWidgets('StaffManagementScreen lets Owner add a cashier with 4-digit PIN',
      (WidgetTester tester) async {
    SharedPreferences.setMockInitialValues({});
    final container = ProviderContainer();
    addTearDown(container.dispose);

    await container.read(ownerPinProvider.notifier).setPin('1234');
    await container.read(ownerPinProvider.notifier).setCashierMode(true);

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const MaterialApp(
          home: StaffManagementScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('No Cashiers Added Yet'), findsOneWidget);

    await tester.tap(find.text('Add First Cashier'));
    await tester.pumpAndSettle();

    await tester.enterText(
      find.widgetWithText(TextFormField, 'Cashier Name'),
      'Kasun',
    );
    // Try using Owner PIN 1234 -> blocked!
    await tester.enterText(
      find.widgetWithText(TextFormField, '4-Digit Cashier PIN'),
      '1234',
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Confirm 4-Digit PIN'),
      '1234',
    );
    await tester.tap(find.widgetWithText(FilledButton, 'Add Cashier'));
    await tester.pumpAndSettle();
    expect(
      find.text('Cannot use the same PIN as the Owner PIN'),
      findsOneWidget,
    );

    // Enter unique Cashier PIN 2222 -> succeeds!
    await tester.enterText(
      find.widgetWithText(TextFormField, '4-Digit Cashier PIN'),
      '2222',
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Confirm 4-Digit PIN'),
      '2222',
    );
    await tester.tap(find.widgetWithText(FilledButton, 'Add Cashier'));
    await tester.pumpAndSettle();

    expect(find.text('Kasun'), findsOneWidget);
    expect(container.read(staffCashiersProvider).cashiers.length, 1);
  });

  testWidgets(
      'StaffSwitcherSheet switches cashiers via PIN and DailyReportScreen renders Sales by Cashier',
      (WidgetTester tester) async {
    SharedPreferences.setMockInitialValues({});
    final container = ProviderContainer(
      overrides: [
        dailyReportProvider.overrideWith(
          (ref) async => const DailyReportData(
            totalSales: 8000,
            totalProfit: 1500,
            billCount: 6,
            totalCreditBalance: 0,
            lowStockProducts: [],
            cashSales: 8000,
            cashierBreakdown: [
              CashierSalesSummary(
                cashierName: 'Kasun',
                billCount: 4,
                totalSales: 5500,
                cashSales: 5500,
              ),
              CashierSalesSummary(
                cashierName: 'Nimali',
                billCount: 2,
                totalSales: 2500,
                cashSales: 2500,
              ),
            ],
          ),
        ),
      ],
    );
    addTearDown(container.dispose);

    await container.read(ownerPinProvider.notifier).setPin('1234');
    await container.read(ownerPinProvider.notifier).setCashierMode(true);
    await container
        .read(staffCashiersProvider.notifier)
        .addCashier(name: 'Kasun', pin: '2222');
    await container
        .read(staffCashiersProvider.notifier)
        .addCashier(name: 'Nimali', pin: '3333');
    container.read(ownerPinProvider.notifier).lock();

    // 1. Test switching from Kasun -> Nimali with PIN 3333 in StaffSwitcherSheet
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (context) => ElevatedButton(
                onPressed: () => StaffSwitcherSheet.show(context),
                child: const Text('Switch'),
              ),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Switch'));
    await tester.pumpAndSettle();

    expect(find.text('Kasun'), findsOneWidget);
    expect(find.text('Nimali'), findsOneWidget);

    await tester.tap(find.text('Nimali'));
    await tester.pumpAndSettle();

    // Enter Nimali's 4-digit PIN (3-3-3-3)
    for (var i = 0; i < 4; i++) {
      await tester.tap(find.text('3'));
    }
    await tester.pumpAndSettle();

    expect(container.read(activeOperatorNameProvider), 'Nimali');

    // 2. Unlock Owner Mode and check Sales by Cashier card on DailyReportScreen
    container.read(ownerPinProvider.notifier).unlockWithPin('1234');
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const MaterialApp(
          home: DailyReportScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.drag(find.byType(ListView).last, const Offset(0, -450));
    await tester.pumpAndSettle();
    expect(find.text('Sales by Cashier'), findsOneWidget);
    expect(find.text('Kasun'), findsOneWidget);
    expect(find.text('Nimali'), findsOneWidget);
    expect(find.text('Rs. 5,500.00'), findsOneWidget);
  });

  testWidgets(
      'GroceryPosApp shows RoleSelectionScreen after login and logs in Cashier via PIN',
      (WidgetTester tester) async {
    SharedPreferences.setMockInitialValues({
      ShopSwitchNotifier.kLastUserId: 'user-1',
      ShopSwitchNotifier.kLastUserEmail: 'owner@grocery.lk',
    });

    final container = ProviderContainer(
      overrides: [
        currentAuthUserProvider.overrideWithValue(
          const AuthUserInfo(id: 'user-1', email: 'owner@grocery.lk'),
        ),
        productsListProvider.overrideWith((ref) => Stream.value(const [])),
        categoriesListProvider.overrideWith((ref) => Stream.value(const [])),
        customersListProvider.overrideWith((ref) => Stream.value(const [])),
        isOnlineProvider.overrideWithValue(true),
        syncStatusProvider.overrideWith(
          (ref) async => const SyncStatusInfo(pendingCount: 0),
        ),
      ],
    );
    addTearDown(container.dispose);

    await container.read(ownerPinProvider.notifier).setPin('1234');
    await container.read(ownerPinProvider.notifier).setCashierMode(true);
    await container
        .read(staffCashiersProvider.notifier)
        .addCashier(name: 'Kasun', pin: '2222');
    await container
        .read(staffCashiersProvider.notifier)
        .addCashier(name: 'Nimali', pin: '3333');
    // Simulate fresh login / app launch requiring role selection
    container.read(ownerPinProvider.notifier).requireRoleSelection();

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const GroceryPosApp(),
      ),
    );
    await tester.pumpAndSettle();

    // Post-login RoleSelectionScreen is shown with Owner + Cashiers!
    expect(find.byType(RoleSelectionScreen), findsOneWidget);
    expect(find.text('Who is using the POS?'), findsOneWidget);
    expect(find.text('Owner Login'), findsOneWidget);
    expect(
      find.descendant(
        of: find.byType(RoleSelectionScreen),
        matching: find.text('Kasun'),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: find.byType(RoleSelectionScreen),
        matching: find.text('Nimali'),
      ),
      findsOneWidget,
    );

    // Tap Nimali -> enter Nimali's 4-digit PIN (3-3-3-3)
    await tester.tap(
      find.descendant(
        of: find.byType(RoleSelectionScreen),
        matching: find.text('Nimali'),
      ),
    );
    await tester.pumpAndSettle();
    for (var i = 0; i < 4; i++) {
      await tester.tap(find.text('3'));
    }
    await tester.pumpAndSettle();

    // RoleSelectionScreen dismissed -> POS enters Cashier Mode as Nimali!
    expect(find.byType(RoleSelectionScreen), findsNothing);
    expect(container.read(ownerPinProvider).isCashierRestricted, isTrue);
    expect(container.read(activeOperatorNameProvider), 'Nimali');
    expect(find.text('Nimali'), findsOneWidget);
  });

  test('WhatsAppHelper.buildDigitalReceiptMessage formats EN/SI itemized bills cleanly',
      () {
    final enBill = WhatsAppHelper.buildDigitalReceiptMessage(
      shopName: 'Perera Grocery',
      shopAddress: 'Main St, Kandy',
      shopPhone: '0771234567',
      billNumber: 'POS1-20261225-0088',
      createdAt: DateTime(2026, 12, 25, 18, 30),
      paymentMethod: 'cash',
      items: const [
        (
          name: 'Samba Rice',
          qtyText: '2 kg',
          unitPrice: 250,
          unit: 'kg',
          totalPrice: 500,
        ),
      ],
      subtotal: 500,
      discount: 50,
      totalAmount: 450,
      paidAmount: 500,
      cashierName: 'Kasun',
      footerMessage: 'Thank you!',
      isSinhala: false,
    );
    expect(enBill, contains('*Perera Grocery*'));
    expect(enBill, contains('POS1-20261225-0088'));
    expect(enBill, contains('Staff: Kasun'));
    expect(enBill, contains('Samba Rice'));
    expect(enBill, contains('*TOTAL: Rs. 450.00*'));
    expect(enBill, contains('Balance: Rs. 50.00'));

    final siCredit = WhatsAppHelper.buildDigitalReceiptMessage(
      shopName: 'Perera Grocery',
      billNumber: 'POS1-20261225-0089',
      createdAt: DateTime(2026, 12, 25, 18, 45),
      paymentMethod: 'credit',
      items: const [],
      subtotal: 1500,
      discount: 0,
      totalAmount: 1500,
      paidAmount: 1000,
      customerName: 'Nimal',
      isSinhala: true,
    );
    expect(siCredit, contains('අර්ධ ණය (Partial Credit)'));
    expect(siCredit, contains('හිඟ ණය (Credit Due): Rs. 500.00'));
  });

  testWidgets(
      'BillReceiptDialog renders WhatsApp Receipt button and prompts walk-in number',
      (WidgetTester tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (context) => ElevatedButton(
              onPressed: () {
                showDialog<void>(
                  context: context,
                  builder: (_) => BillReceiptDialog(
                    shopSettings: const ShopSettings(shopName: 'Perera Grocery'),
                    billNumber: 'POS1-20261225-WA01',
                    createdAt: DateTime(2026, 12, 25, 18, 30),
                    items: const [
                      CartItem(
                        productId: 'p1',
                        name: 'Sugar',
                        unit: 'kg',
                        unitPrice: 270,
                        costPrice: 240,
                        qty: 1,
                      ),
                    ],
                    subtotal: 270,
                    discount: 0,
                    totalAmount: 270,
                    paidAmount: 300,
                    paymentMethod: 'cash',
                    cashierName: 'Kasun',
                  ),
                );
              },
              child: const Text('Open Receipt'),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Open Receipt'));
    await tester.pumpAndSettle();

    expect(find.text('Staff: Kasun'), findsOneWidget);
    expect(find.text('WhatsApp Receipt'), findsOneWidget);

    // Walk-in sale has no saved phone -> tapping WhatsApp Receipt opens optional phone dialog
    await tester.tap(find.text('WhatsApp Receipt'));
    await tester.pumpAndSettle();
    expect(find.text('Send WhatsApp Receipt'), findsOneWidget);
    expect(find.text('WhatsApp Number (Optional)'), findsOneWidget);

    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(find.text('Send WhatsApp Receipt'), findsNothing);
  });
}
