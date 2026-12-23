import 'package:drift/drift.dart';
import 'package:uuid/uuid.dart';
import 'app_database.dart';

class SampleProductsSeeder {
  static const _samples = [
    (
      name: 'Samba Rice (සම්බා හාල්)',
      barcode: '479100000101',
      unit: 'kg',
      cost: 215.0,
      price: 245.0,
      stock: 50.0,
      lowAlert: 10.0,
    ),
    (
      name: 'Red Kakulu Rice (රතු කැකුළු)',
      barcode: '479100000102',
      unit: 'kg',
      cost: 195.0,
      price: 225.0,
      stock: 40.0,
      lowAlert: 10.0,
    ),
    (
      name: 'White Sugar (සුදු සීනි)',
      barcode: '479100000103',
      unit: 'kg',
      cost: 240.0,
      price: 270.0,
      stock: 30.0,
      lowAlert: 8.0,
    ),
    (
      name: 'Mysore Dhal (පරිප්පු)',
      barcode: '479100000104',
      unit: 'g',
      cost: 0.30,
      price: 0.36,
      stock: 15000.0,
      lowAlert: 3000.0,
    ),
    (
      name: 'Coconut Oil (පොල් තෙල්)',
      barcode: '479100000105',
      unit: 'l',
      cost: 580.0,
      price: 650.0,
      stock: 18.0,
      lowAlert: 5.0,
    ),
    (
      name: 'Big Onions (ලොකු ළූණු)',
      barcode: '479100000106',
      unit: 'kg',
      cost: 220.0,
      price: 260.0,
      stock: 20.0,
      lowAlert: 5.0,
    ),
    (
      name: 'Potatoes (අල)',
      barcode: '479100000107',
      unit: 'kg',
      cost: 260.0,
      price: 310.0,
      stock: 4.0, // Low stock for testing alerts
      lowAlert: 5.0,
    ),
    (
      name: 'Ceylon Tea Dust (තේ කොළ)',
      barcode: '479100000108',
      unit: 'g',
      cost: 1.80,
      price: 2.20,
      stock: 5000.0,
      lowAlert: 1000.0,
    ),
    (
      name: 'Anchor Milk Powder 400g',
      barcode: '479100000201',
      unit: 'pcs',
      cost: 1020.0,
      price: 1120.0,
      stock: 15.0,
      lowAlert: 5.0,
    ),
    (
      name: 'Sunlight Soap 115g',
      barcode: '479100000202',
      unit: 'pcs',
      cost: 115.0,
      price: 135.0,
      stock: 36.0,
      lowAlert: 10.0,
    ),
    (
      name: 'Munchee Cream Cracker 190g',
      barcode: '479100000203',
      unit: 'pcs',
      cost: 185.0,
      price: 220.0,
      stock: 24.0,
      lowAlert: 6.0,
    ),
    (
      name: 'Prima KottuMee 80g',
      barcode: '479100000204',
      unit: 'pcs',
      cost: 110.0,
      price: 130.0,
      stock: 48.0,
      lowAlert: 10.0,
    ),
    (
      name: 'Fresh Eggs (බිත්තර)',
      barcode: '479100000205',
      unit: 'pcs',
      cost: 38.0,
      price: 45.0,
      stock: 60.0,
      lowAlert: 15.0,
    ),
    (
      name: 'Sandwich Bread (පාන්)',
      barcode: '479100000206',
      unit: 'pcs',
      cost: 140.0,
      price: 165.0,
      stock: 3.0, // Low stock for testing alerts
      lowAlert: 5.0,
    ),
    (
      name: 'Coca-Cola 1.5L',
      barcode: '479100000207',
      unit: 'pcs',
      cost: 340.0,
      price: 400.0,
      stock: 12.0,
      lowAlert: 4.0,
    ),
    (
      name: 'Milo Packet 180ml',
      barcode: '479100000208',
      unit: 'pcs',
      cost: 110.0,
      price: 130.0,
      stock: 0.0, // Out of stock for testing stock block
      lowAlert: 6.0,
    ),
  ];

  /// Inserts sample grocery products that do not already exist (matched by barcode or name).
  /// Returns the number of newly added products.
  static Future<int> seed(AppDatabase db) async {
    final existing = await db.select(db.products).get();
    final existingBarcodes = existing
        .map((p) => p.barcode?.trim().toLowerCase())
        .whereType<String>()
        .toSet();
    final existingNames =
        existing.map((p) => p.name.trim().toLowerCase()).toSet();

    const uuid = Uuid();
    int added = 0;

    for (final s in _samples) {
      if (existingBarcodes.contains(s.barcode.toLowerCase()) ||
          existingNames.contains(s.name.toLowerCase())) {
        continue;
      }

      await db.productsDao.upsertProduct(
        ProductsCompanion(
          id: Value(uuid.v4()),
          name: Value(s.name),
          barcode: Value(s.barcode),
          unit: Value(s.unit),
          costPrice: Value(s.cost),
          sellingPrice: Value(s.price),
          stockQty: Value(s.stock),
          lowStockAlert: Value(s.lowAlert),
          updatedAt: Value(DateTime.now()),
          isSynced: const Value(false),
        ),
      );
      added++;
    }

    return added;
  }
}
