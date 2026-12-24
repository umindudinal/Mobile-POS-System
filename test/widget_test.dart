import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pos_system/app.dart';
import 'package:pos_system/core/network/connectivity_provider.dart';
import 'package:pos_system/core/services/sync_service.dart';
import 'package:pos_system/core/utils/scale_barcode_parser.dart';
import 'package:pos_system/features/auth/providers/auth_provider.dart';
import 'package:pos_system/features/billing/presentation/widgets/weight_input_dialog.dart';
import 'package:pos_system/features/billing/providers/cart_provider.dart';
import 'package:pos_system/features/credit_ledger/providers/credit_provider.dart';
import 'package:pos_system/features/products/providers/product_list_provider.dart';
import 'package:pos_system/features/reports/presentation/bill_history_screen.dart';
import 'package:pos_system/features/reports/providers/reports_provider.dart';
import 'package:pos_system/features/settings/providers/owner_pin_provider.dart';
import 'package:pos_system/shared/widgets/app_lock_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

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
    expect(find.text('ණය පොත'), findsOneWidget);
    expect(find.text('Reports'), findsOneWidget);

    // Open Shop Settings via top AppBar gear icon
    await tester.tap(find.byTooltip('Shop Settings'));
    await tester.pumpAndSettle();

    expect(find.text('Shop Settings (කඩේ විස්තර)'), findsOneWidget);
    expect(find.text('owner@grocery.lk'), findsOneWidget);
    expect(find.text('Sign Out'), findsOneWidget);
    expect(find.text('POS App PIN Lock (Auto-Lock)'), findsOneWidget);
    expect(find.text('Cloud Backup & Phone Restore'), findsOneWidget);
    expect(find.text('3 items waiting to backup'), findsOneWidget);

    await tester.drag(find.byType(ListView).last, const Offset(0, -800));
    await tester.pumpAndSettle();
    await tester.drag(find.byType(ListView).last, const Offset(0, -800));
    await tester.pumpAndSettle();
    expect(find.text('Live Receipt Preview'), findsOneWidget);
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
    await tester.tap(find.text('මුදල (Rs.)'));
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

    expect(find.text('Bill History (පරණ බිල්)'), findsOneWidget);
    expect(find.text('0 Bills'), findsOneWidget);
    expect(find.text('තවම බිල් කිසිවක් නෑ'), findsOneWidget);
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
      find.text('POS එක unlock කිරීමට 4-digit PIN එක ඇතුළත් කරන්න'),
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
}
