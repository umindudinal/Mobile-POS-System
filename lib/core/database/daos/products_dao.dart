import 'package:drift/drift.dart';
import '../app_database.dart';
import '../tables/products_table.dart';

part 'products_dao.g.dart';

@DriftAccessor(tables: [Products])
class ProductsDao extends DatabaseAccessor<AppDatabase>
    with _$ProductsDaoMixin {
  ProductsDao(super.db);

  Stream<List<Product>> watchAllActiveProducts() {
    return (select(products)
          ..where((t) => t.isActive.equals(true))
          ..orderBy([(t) => OrderingTerm(expression: t.name)]))
        .watch();
  }

  Future<Product?> getByBarcode(String barcode) {
    return (select(products)..where((t) => t.barcode.equals(barcode)))
        .getSingleOrNull();
  }

  Future<List<Product>> searchByName(String query) {
    return (select(products)
          ..where((t) => t.isActive.equals(true) & t.name.like('%$query%'))
          ..orderBy([(t) => OrderingTerm(expression: t.name)]))
        .get();
  }

  Future<void> upsertProduct(ProductsCompanion entry) {
    return into(products).insertOnConflictUpdate(entry);
  }

  Future<void> reduceStock(String productId, double qtySold) async {
    final existing = await (select(products)
          ..where((t) => t.id.equals(productId)))
        .getSingleOrNull();
    if (existing == null) return;

    await (update(products)..where((t) => t.id.equals(productId))).write(
      ProductsCompanion(
        stockQty: Value(existing.stockQty - qtySold),
        updatedAt: Value(DateTime.now()),
        isSynced: const Value(false),
      ),
    );
  }
}