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

  Stream<List<Sale>> watchRecentSales({int limit = 20}) {
    return (select(sales)
          ..orderBy([(t) => OrderingTerm.desc(t.createdAt)])
          ..limit(limit))
        .watch();
  }
}