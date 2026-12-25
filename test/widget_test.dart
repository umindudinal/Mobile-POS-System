import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pos_system/app.dart';
import 'package:pos_system/core/l10n/app_language_provider.dart';
import 'package:pos_system/core/network/connectivity_provider.dart';
import 'package:pos_system/core/services/sync_service.dart';
import 'package:pos_system/core/utils/scale_barcode_parser.dart';
import 'package:pos_system/features/auth/providers/auth_provider.dart';
import 'package:pos_system/features/auth/presentation/forgot_password_screen.dart';
import 'package:pos_system/features/auth/presentation/reset_password_screen.dart';
import 'package:pos_system/features/auth/presentation/shop_switch_screen.dart';
import 'package:pos_system/features/auth/providers/shop_switch_provider.dart';
import 'package:pos_system/features/billing/presentation/widgets/weight_input_dialog.dart';
import 'package:pos_system/features/billing/providers/cart_provider.dart';
import 'package:pos_system/features/credit_ledger/providers/credit_provider.dart';
import 'package:pos_system/features/products/presentation/add_edit_product_screen.dart';
import 'package:pos_system/features/products/providers/categories_provider.dart';
import 'package:pos_system/features/products/providers/product_list_provider.dart';
import 'package:pos_system/features/reports/presentation/bill_history_screen.dart';
import 'package:pos_system/features/reports/providers/reports_provider.dart';
import 'package:pos_system/features/settings/providers/owner_pin_provider.dart';
import 'package:pos_system/features/settings/providers/shop_settings_provider.dart';
import 'package:pos_system/shared/widgets/app_lock_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _FakeAuthService extends Fake implements AuthService {
  String? resetEmailSent;
  String? verifiedEmail;
  String? verifiedCode;
  String? updatedPassword;

  @override
  Future<void> sendPasswordReset(String email) async {
    resetEmailSent = email.trim();
  }

  @override
  Future<void> verifyRecoveryCode({
    required String email,
    required String code,
  }) async {
    verifiedEmail = email.trim();
    verifiedCode = code.trim();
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
    expect(find.text('POS App PIN Lock (Auto-Lock)'), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();

    // 3. Navigate to Cloud Backup & Data
    await tester.tap(find.text('Cloud Backup & Data'));
    await tester.pumpAndSettle();
    expect(find.text('Cloud Backup & Phone Restore'), findsOneWidget);
    expect(find.text('3 items waiting to backup'), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();

    // 4. Navigate to General & Printer and test live EN -> සිංහල switch!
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

  testWidgets('ForgotPasswordScreen completes 3-step email -> OTP -> new password flow',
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

    // Type email on LoginScreen and tap Forgot Password?
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Email Address'),
      'owner@shop.lk',
    );
    await tester.tap(find.text('Forgot Password?'));
    await tester.pumpAndSettle();

    expect(find.byType(ForgotPasswordScreen), findsOneWidget);
    expect(find.text('owner@shop.lk'), findsOneWidget);

    // Step 1: Send Reset Email
    await tester.tap(find.text('Send Reset Email'));
    await tester.pumpAndSettle();

    expect(fakeAuth.resetEmailSent, 'owner@shop.lk');
    expect(find.text('Check Your Email'), findsOneWidget);

    // Step 2: Expand optional OTP code entry and verify
    await tester.ensureVisible(find.text('Have a code?'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Have a code?'));
    await tester.pumpAndSettle();

    await tester.ensureVisible(
      find.widgetWithText(TextFormField, 'Recovery Code (OTP)'),
    );
    await tester.pumpAndSettle();
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Recovery Code (OTP)'),
      '654321',
    );
    await tester.ensureVisible(find.text('Verify Code'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Verify Code'));
    await tester.pumpAndSettle();

    expect(fakeAuth.verifiedEmail, 'owner@shop.lk');
    expect(fakeAuth.verifiedCode, '654321');
    expect(find.text('Create New Password'), findsOneWidget);

    // Step 3: Set New Password
    await tester.enterText(
      find.widgetWithText(TextFormField, 'New Password'),
      'newSecret123',
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Confirm New Password'),
      'newSecret123',
    );
    await tester.tap(find.text('Update Password'));
    await tester.pumpAndSettle();

    expect(fakeAuth.updatedPassword, 'newSecret123');
    expect(find.byType(ForgotPasswordScreen), findsNothing);
  });

  testWidgets('GroceryPosApp shows ResetPasswordScreen when passwordRecovery is active',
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

    container.read(passwordRecoveryProvider.notifier).markRecoveryPending();

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const GroceryPosApp(),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byType(ResetPasswordScreen), findsOneWidget);
    expect(find.text('Create Your New Password'), findsOneWidget);

    await tester.enterText(
      find.widgetWithText(TextFormField, 'New Password'),
      'shopPass99',
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Confirm New Password'),
      'shopPass99',
    );
    await tester.tap(find.text('Update Password'));
    await tester.pumpAndSettle();

    expect(fakeAuth.updatedPassword, 'shopPass99');
    expect(container.read(passwordRecoveryProvider), isFalse);
    expect(find.byType(ResetPasswordScreen), findsNothing);
  });
}
