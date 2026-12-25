import 'package:drift/drift.dart';
import '../app_database.dart';
import '../tables/sales_table.dart';
import '../tables/sale_items_table.dart';
import '../tables/products_table.dart';
import '../tables/customers_table.dart';

part 'sales_dao.g.dart';

@DriftAccessor(tables: [Sales, SaleItems, Products, Customers])
class SalesDao extends DatabaseAccessor<AppDatabase> with _$SalesDaoMixin {
  SalesDao(super.db);

  Future<void> completeSale({
    required SalesCompanion sale,
    required List<SaleItemsCompanion> items,
  }) async {
    await transaction(() async {
      // 1. Insert sale header
      await into(sales).insert(sale);

      // 2. Insert each sale item & reduce product stock
      for (final item in items) {
        await into(saleItems).insert(item);

        final productId = item.productId.value;
        if (productId != null) {
          final existing = await (select(products)
                ..where((t) => t.id.equals(productId)))
              .getSingleOrNull();
          if (existing != null) {
            await (update(products)..where((t) => t.id.equals(productId)))
                .write(
              ProductsCompanion(
                stockQty: Value(existing.stockQty - item.qty.value),
                updatedAt: Value(DateTime.now()),
                isSynced: const Value(false),
              ),
            );
          }
        }
      }

      // 3. If it's a credit sale (or partial payment), update customer balance
      final customerId = sale.customerId.value;
      final balanceDue = sale.totalAmount.value - sale.paidAmount.value;
      if (customerId != null && balanceDue > 0) {
        final customer = await (select(customers)
              ..where((t) => t.id.equals(customerId)))
            .getSingleOrNull();
        if (customer != null) {
          await (update(customers)..where((t) => t.id.equals(customerId)))
              .write(
            CustomersCompanion(
              creditBalance: Value(customer.creditBalance + balanceDue),
              isSynced: const Value(false),
            ),
          );
        }
      }
    });
  }

  /// Atomically voids/refunds a completed sale:
  /// 1. Marks the sale status as `'voided'` (idempotent: returns `false` if already voided/missing)
  /// 2. Restores sold quantities back into `Products.stockQty`
  /// 3. Deducts any unpaid credit balance from `Customers.creditBalance`
  Future<bool> voidSale(String saleId) async {
    return transaction<bool>(() async {
      final sale = await (select(sales)..where((t) => t.id.equals(saleId)))
          .getSingleOrNull();
      if (sale == null || sale.status != 'completed') {
        return false;
      }

      // 1. Restore stock for every line item
      final items =
          await (select(saleItems)..where((t) => t.saleId.equals(saleId)))
              .get();
      final now = DateTime.now();
      for (final item in items) {
        final productId = item.productId;
        if (productId != null) {
          final existing = await (select(products)
                ..where((t) => t.id.equals(productId)))
              .getSingleOrNull();
          if (existing != null) {
            await (update(products)..where((t) => t.id.equals(productId)))
                .write(
              ProductsCompanion(
                stockQty: Value(existing.stockQty + item.qty),
                updatedAt: Value(now),
                isSynced: const Value(false),
              ),
            );
          }
        }
      }

      // 2. Restore customer's credit balance if this bill added unpaid credit
      final customerId = sale.customerId;
      final unpaidCredit =
          (sale.totalAmount - sale.paidAmount).clamp(0.0, double.infinity);
      if (customerId != null && unpaidCredit > 0) {
        final customer = await (select(customers)
              ..where((t) => t.id.equals(customerId)))
            .getSingleOrNull();
        if (customer != null) {
          final updatedBalance =
              (customer.creditBalance - unpaidCredit).clamp(0.0, double.infinity);
          final cleanedBalance = updatedBalance < 0.005 ? 0.0 : updatedBalance;
          await (update(customers)..where((t) => t.id.equals(customerId)))
              .write(
            CustomersCompanion(
              creditBalance: Value(cleanedBalance),
              isSynced: const Value(false),
            ),
          );
        }
      }

      // 3. Mark sale as voided
      await (update(sales)..where((t) => t.id.equals(saleId))).write(
        const SalesCompanion(
          status: Value('voided'),
          isSynced: Value(false),
        ),
      );

      return true;
    });
  }

  Stream<List<Sale>> watchRecentSales({int limit = 20}) {
    return (select(sales)
          ..orderBy([(t) => OrderingTerm.desc(t.createdAt)])
          ..limit(limit))
        .watch();
  }

  Stream<List<Sale>> watchAllSales() {
    return (select(sales)
          ..orderBy([(t) => OrderingTerm.desc(t.createdAt)]))
        .watch();
  }

  Future<List<SaleItem>> getItemsForSale(String saleId) {
    return (select(saleItems)..where((t) => t.saleId.equals(saleId))).get();
  }

  Future<Customer?> getCustomerById(String customerId) {
    return (select(customers)..where((t) => t.id.equals(customerId)))
        .getSingleOrNull();
  }

  Future<Map<String, String>> getProductUnitsMap(
    Iterable<String> productIds,
  ) async {
    final ids = productIds.toSet().toList();
    if (ids.isEmpty) return const {};
    final rows = await (select(products)..where((t) => t.id.isIn(ids))).get();
    return {for (final p in rows) p.id: p.unit};
  }
}
