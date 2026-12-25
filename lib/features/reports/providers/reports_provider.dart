import 'package:drift/drift.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/legacy.dart';
import '../../../core/database/app_database.dart';
import '../../../core/database/database_provider.dart';
import '../../settings/providers/staff_cashiers_provider.dart';

enum ReportPeriod { today, week, month, custom }

class ReportFilterState {
  final ReportPeriod period;
  final DateTime startDate; // inclusive, 00:00:00
  final DateTime endDate; // exclusive, next day 00:00:00

  const ReportFilterState({
    required this.period,
    required this.startDate,
    required this.endDate,
  });

  factory ReportFilterState.forPeriod(ReportPeriod period, {DateTime? now}) {
    final ref = now ?? DateTime.now();
    final startOfToday = DateTime(ref.year, ref.month, ref.day);
    final endOfToday = startOfToday.add(const Duration(days: 1));

    switch (period) {
      case ReportPeriod.today:
        return ReportFilterState(
          period: ReportPeriod.today,
          startDate: startOfToday,
          endDate: endOfToday,
        );
      case ReportPeriod.week:
        return ReportFilterState(
          period: ReportPeriod.week,
          startDate: startOfToday.subtract(const Duration(days: 6)),
          endDate: endOfToday,
        );
      case ReportPeriod.month:
        return ReportFilterState(
          period: ReportPeriod.month,
          startDate: DateTime(ref.year, ref.month, 1),
          endDate: endOfToday,
        );
      case ReportPeriod.custom:
        return ReportFilterState(
          period: ReportPeriod.custom,
          startDate: startOfToday,
          endDate: endOfToday,
        );
    }
  }

  DateTime get inclusiveEndDate => endDate.subtract(const Duration(days: 1));
}

class ReportFilterNotifier extends StateNotifier<ReportFilterState> {
  ReportFilterNotifier()
      : super(ReportFilterState.forPeriod(ReportPeriod.today));

  void selectPeriod(ReportPeriod period) {
    state = ReportFilterState.forPeriod(period);
  }

  void selectCustomRange(DateTime start, DateTime endInclusive) {
    final s = DateTime(start.year, start.month, start.day);
    final e = DateTime(endInclusive.year, endInclusive.month, endInclusive.day)
        .add(const Duration(days: 1));
    state = ReportFilterState(
      period: ReportPeriod.custom,
      startDate: s,
      endDate: e.isAfter(s) ? e : s.add(const Duration(days: 1)),
    );
  }
}

final reportFilterProvider =
    StateNotifierProvider<ReportFilterNotifier, ReportFilterState>((ref) {
  return ReportFilterNotifier();
});

class TopProductSummary {
  final String productKey;
  final String productName;
  final String unit;
  final double qtySold;
  final double totalRevenue;
  final double totalProfit;

  const TopProductSummary({
    required this.productKey,
    required this.productName,
    required this.unit,
    required this.qtySold,
    required this.totalRevenue,
    required this.totalProfit,
  });
}

class CashierSalesSummary {
  final String cashierName;
  final int billCount;
  final double totalSales;
  final double cashSales;
  final double digitalSales;
  final double creditSales;

  const CashierSalesSummary({
    required this.cashierName,
    required this.billCount,
    required this.totalSales,
    this.cashSales = 0.0,
    this.digitalSales = 0.0,
    this.creditSales = 0.0,
  });
}

class DailyReportData {
  final double totalSales;
  final double totalProfit;
  final int billCount;
  final double totalCreditBalance;
  final List<Product> lowStockProducts;
  final double cashSales;
  final double cardSales;
  final double qrSales;
  final double creditSales;
  final double creditCollections;
  final double totalDiscounts;
  final int voidedBillCount;
  final List<TopProductSummary> topProducts;
  final List<CashierSalesSummary> cashierBreakdown;

  const DailyReportData({
    required this.totalSales,
    required this.totalProfit,
    required this.billCount,
    required this.totalCreditBalance,
    required this.lowStockProducts,
    this.cashSales = 0.0,
    this.cardSales = 0.0,
    this.qrSales = 0.0,
    this.creditSales = 0.0,
    this.creditCollections = 0.0,
    this.totalDiscounts = 0.0,
    this.voidedBillCount = 0,
    this.topProducts = const [],
    this.cashierBreakdown = const [],
  });

  /// Expected physical cash in drawer = Cash Sales (+ partial credit cash) + Credit Payments Collected.
  /// Card and LankaQR payments are tracked separately as digital sales.
  double get cashInDrawer => cashSales + creditCollections;

  double get digitalSales => cardSales + qrSales;
}

final dailyReportProvider =
    FutureProvider.autoDispose<DailyReportData>((ref) async {
  final db = ref.watch(appDatabaseProvider);
  final filter = ref.watch(reportFilterProvider);
  final saleCashierMap = ref.watch(saleCashierLogProvider);

  // 1. Fetch all sales in selected period
  final periodSales = await (db.select(db.sales)
        ..where((t) =>
            t.createdAt.isBiggerOrEqualValue(filter.startDate) &
            t.createdAt.isSmallerThanValue(filter.endDate)))
      .get();

  double totalSales = 0.0;
  double cashSales = 0.0;
  double cardSales = 0.0;
  double qrSales = 0.0;
  double creditSales = 0.0;
  double totalDiscounts = 0.0;
  int completedCount = 0;
  int voidedCount = 0;
  final completedSaleIds = <String>[];
  final cashierAgg = <String, ({
    int bills,
    double total,
    double cash,
    double digital,
    double credit,
  })>{};

  for (final s in periodSales) {
    if (s.status != 'completed') {
      voidedCount++;
      continue;
    }
    completedCount++;
    completedSaleIds.add(s.id);
    totalSales += s.totalAmount;
    totalDiscounts += s.discount;

    final paidClamped = s.paidAmount.clamp(0.0, s.totalAmount);
    final unpaid = (s.totalAmount - paidClamped).clamp(0.0, double.infinity);

    double saleCash = 0.0;
    double saleDigital = 0.0;
    double saleCredit = 0.0;

    switch (s.paymentMethod) {
      case 'cash':
        saleCash = s.totalAmount;
        cashSales += s.totalAmount;
      case 'card':
        saleDigital = s.totalAmount;
        cardSales += s.totalAmount;
      case 'qr':
        saleDigital = s.totalAmount;
        qrSales += s.totalAmount;
      default:
        // Credit sale (full or partial cash upfront)
        saleCash = paidClamped;
        saleCredit = unpaid;
        cashSales += paidClamped;
        creditSales += unpaid;
    }

    final staffName = (s.cashierName != null && s.cashierName!.trim().isNotEmpty)
        ? s.cashierName!.trim()
        : (saleCashierMap[s.id] ?? 'Owner');
    final prev = cashierAgg[staffName];
    if (prev == null) {
      cashierAgg[staffName] = (
        bills: 1,
        total: s.totalAmount,
        cash: saleCash,
        digital: saleDigital,
        credit: saleCredit,
      );
    } else {
      cashierAgg[staffName] = (
        bills: prev.bills + 1,
        total: prev.total + s.totalAmount,
        cash: prev.cash + saleCash,
        digital: prev.digital + saleDigital,
        credit: prev.credit + saleCredit,
      );
    }
  }

  final cashierBreakdown = cashierAgg.entries
      .map(
        (e) => CashierSalesSummary(
          cashierName: e.key,
          billCount: e.value.bills,
          totalSales: e.value.total,
          cashSales: e.value.cash,
          digitalSales: e.value.digital,
          creditSales: e.value.credit,
        ),
      )
      .toList()
    ..sort((a, b) => b.totalSales.compareTo(a.totalSales));

  // 2. Fetch credit payments collected during selected period
  final periodPayments = await (db.select(db.creditPayments)
        ..where((t) =>
            t.createdAt.isBiggerOrEqualValue(filter.startDate) &
            t.createdAt.isSmallerThanValue(filter.endDate)))
      .get();
  final creditCollections =
      periodPayments.fold(0.0, (sum, cp) => sum + cp.amount);

  // 3. Load active products (for low stock & unit lookup for top sellers)
  final allProducts = await (db.select(db.products)
        ..where((t) => t.isActive.equals(true)))
      .get();
  final unitByProductId = {for (final p in allProducts) p.id: p.unit};
  final lowStock =
      allProducts.where((p) => p.stockQty <= p.lowStockAlert).toList();

  // 4. Calculate net profit (after discounts) & aggregate Top Selling products
  double totalProfit = 0.0;
  final topProducts = <TopProductSummary>[];
  if (completedSaleIds.isNotEmpty) {
    final items = await (db.select(db.saleItems)
          ..where((t) => t.saleId.isIn(completedSaleIds)))
        .get();

    final agg = <String, ({
      String name,
      String unit,
      double qty,
      double revenue,
      double profit,
    })>{};

    for (final item in items) {
      final itemProfit = (item.unitPrice - item.costPrice) * item.qty;
      totalProfit += itemProfit;

      final key = item.productId ?? item.productName.trim().toLowerCase();
      final unit = item.productId != null
          ? (unitByProductId[item.productId!] ?? 'pcs')
          : 'pcs';
      final prev = agg[key];
      if (prev == null) {
        agg[key] = (
          name: item.productName,
          unit: unit,
          qty: item.qty,
          revenue: item.totalPrice,
          profit: itemProfit,
        );
      } else {
        agg[key] = (
          name: prev.name,
          unit: prev.unit,
          qty: prev.qty + item.qty,
          revenue: prev.revenue + item.totalPrice,
          profit: prev.profit + itemProfit,
        );
      }
    }
    totalProfit -= totalDiscounts;

    final sorted = agg.entries.toList()
      ..sort((a, b) => b.value.revenue.compareTo(a.value.revenue));
    for (final entry in sorted.take(5)) {
      topProducts.add(
        TopProductSummary(
          productKey: entry.key,
          productName: entry.value.name,
          unit: entry.value.unit,
          qtySold: entry.value.qty,
          totalRevenue: entry.value.revenue,
          totalProfit: entry.value.profit,
        ),
      );
    }
  }

  // 5. Total outstanding credit across all customers
  final customers = await db.select(db.customers).get();
  final totalCredit = customers.fold(0.0, (sum, c) => sum + c.creditBalance);

  return DailyReportData(
    totalSales: totalSales,
    totalProfit: totalProfit,
    billCount: completedCount,
    totalCreditBalance: totalCredit,
    lowStockProducts: lowStock,
    cashSales: cashSales,
    cardSales: cardSales,
    qrSales: qrSales,
    creditSales: creditSales,
    creditCollections: creditCollections,
    totalDiscounts: totalDiscounts,
    voidedBillCount: voidedCount,
    topProducts: topProducts,
    cashierBreakdown: cashierBreakdown,
  );
});

final salesHistoryProvider = StreamProvider<List<Sale>>((ref) {
  final db = ref.watch(appDatabaseProvider);
  return db.salesDao.watchAllSales();
});
