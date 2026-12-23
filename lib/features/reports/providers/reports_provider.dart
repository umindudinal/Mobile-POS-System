import 'package:drift/drift.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/database/app_database.dart';
import '../../../core/database/database_provider.dart';

class DailyReportData {
  final double totalSales;
  final double totalProfit;
  final int billCount;
  final double totalCreditBalance;
  final List<Product> lowStockProducts;

  const DailyReportData({
    required this.totalSales,
    required this.totalProfit,
    required this.billCount,
    required this.totalCreditBalance,
    required this.lowStockProducts,
  });
}

final dailyReportProvider = FutureProvider.autoDispose<DailyReportData>((ref) async {
  final db = ref.watch(appDatabaseProvider);

  final now = DateTime.now();
  final startOfDay = DateTime(now.year, now.month, now.day);
  final endOfDay = startOfDay.add(const Duration(days: 1));

  // 1. අද දවසේ sales ටික ගන්නවා
  final todaySales = await (db.select(db.sales)
        ..where((t) =>
            t.createdAt.isBiggerOrEqualValue(startOfDay) &
            t.createdAt.isSmallerThanValue(endOfDay)))
      .get();

  double totalSales = 0.0;
  final saleIds = <String>[];
  for (final s in todaySales) {
    totalSales += s.totalAmount;
    saleIds.add(s.id);
  }

  // 2. අද විකුණපු බඩු වලින් ලාභය ගණනය කරනවා (unitPrice - costPrice) * qty
  double totalProfit = 0.0;
  if (saleIds.isNotEmpty) {
    final items = await (db.select(db.saleItems)
          ..where((t) => t.saleId.isIn(saleIds)))
        .get();
    for (final item in items) {
      totalProfit += (item.unitPrice - item.costPrice) * item.qty;
    }
  }

  // 3. මුළු හිඟ ණය එකතුව ගන්නවා
  final customers = await db.select(db.customers).get();
  final totalCredit = customers.fold(0.0, (sum, c) => sum + c.creditBalance);

  // 4. Low-stock products ටික හොයනවා
  final allProducts = await (db.select(db.products)
        ..where((t) => t.isActive.equals(true)))
      .get();
  final lowStock = allProducts
      .where((p) => p.stockQty <= p.lowStockAlert)
      .toList();

  return DailyReportData(
    totalSales: totalSales,
    totalProfit: totalProfit,
    billCount: todaySales.length,
    totalCreditBalance: totalCredit,
    lowStockProducts: lowStock,
  );
});

final salesHistoryProvider = StreamProvider<List<Sale>>((ref) {
  final db = ref.watch(appDatabaseProvider);
  return db.salesDao.watchAllSales();
});