import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pos_system/app.dart';
import 'package:pos_system/core/network/connectivity_provider.dart';
import 'package:pos_system/core/services/sync_service.dart';
import 'package:pos_system/features/auth/providers/auth_provider.dart';
import 'package:pos_system/features/billing/providers/cart_provider.dart';
import 'package:pos_system/features/credit_ledger/providers/credit_provider.dart';
import 'package:pos_system/features/products/providers/product_list_provider.dart';
import 'package:pos_system/features/reports/providers/reports_provider.dart';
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
    expect(find.text('Settings'), findsOneWidget);

    // Switch to Settings tab via Bottom Navigation Bar
    await tester.tap(find.text('Settings'));
    await tester.pumpAndSettle();

    expect(find.text('Shop Settings (කඩේ විස්තර)'), findsOneWidget);
    expect(find.text('owner@grocery.lk'), findsOneWidget);
    expect(find.text('Sign Out'), findsOneWidget);
    expect(find.text('Cloud Backup & Phone Restore'), findsOneWidget);
    expect(find.text('3 items waiting to backup'), findsOneWidget);
    expect(find.text('Backup Now'), findsOneWidget);
    expect(find.text('Restore'), findsOneWidget);

    await tester.drag(find.byType(ListView).last, const Offset(0, -1000));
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
}
