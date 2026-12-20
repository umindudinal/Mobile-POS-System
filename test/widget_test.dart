import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pos_system/app.dart';
import 'package:pos_system/core/network/connectivity_provider.dart';
import 'package:pos_system/features/credit_ledger/providers/credit_provider.dart';
import 'package:pos_system/features/products/providers/product_list_provider.dart';
import 'package:pos_system/features/reports/providers/reports_provider.dart';

void main() {
  testWidgets('POS App loads with bottom navigation and Billing UI', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          productsListProvider.overrideWith((ref) => Stream.value(const [])),
          customersListProvider.overrideWith((ref) => Stream.value(const [])),
          isOnlineProvider.overrideWithValue(true),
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
    expect(find.text('Grocery POS'), findsOneWidget);
    expect(find.text('Billing'), findsOneWidget);
    expect(find.text('Products'), findsOneWidget);
    expect(find.text('ණය පොත'), findsOneWidget);
    expect(find.text('Reports'), findsOneWidget);
  });
}
