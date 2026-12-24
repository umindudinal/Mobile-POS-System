import 'package:drift/drift.dart';
import 'package:uuid/uuid.dart';
import 'app_database.dart';

class SampleProductsSeeder {
  static const _catRice = 'සහල් & ධාන්‍ය (Rice & Grains)';
  static const _catSpices = 'කුළුබඩු (Spices)';
  static const _catProduce = 'එළවළු & තෙල් (Produce & Oil)';
  static const _catDrinks = 'බීම & කිරි (Drinks & Dairy)';
  static const _catBakery = 'බේකරි & බිස්කට් (Bakery & Snacks)';
  static const _catHousehold = 'ගෘහ භාණ්ඩ (Household)';

  static const _samples = [
    (
      name: 'Samba Rice (සම්බා හාල්)',
      category: _catRice,
      barcode: '479100000101',
      unit: 'kg',
      cost: 215.0,
      price: 245.0,
      stock: 50.0,
      lowAlert: 10.0,
    ),
    (
      name: 'Red Kakulu Rice (රතු කැකුළු)',
      category: _catRice,
      barcode: '479100000102',
      unit: 'kg',
      cost: 195.0,
      price: 225.0,
      stock: 40.0,
      lowAlert: 10.0,
    ),
    (
      name: 'White Sugar (සුදු සීනි)',
      category: _catRice,
      barcode: '479100000103',
      unit: 'kg',
      cost: 240.0,
      price: 270.0,
      stock: 30.0,
      lowAlert: 8.0,
    ),
    (
      name: 'Mysore Dhal (පරිප්පු)',
      category: _catRice,
      barcode: '479100000104',
      unit: 'g',
      cost: 0.30,
      price: 0.36,
      stock: 15000.0,
      lowAlert: 3000.0,
    ),
    (
      name: 'Coconut Oil (පොල් තෙල්)',
      category: _catProduce,
      barcode: '479100000105',
      unit: 'l',
      cost: 580.0,
      price: 650.0,
      stock: 18.0,
      lowAlert: 5.0,
    ),
    (
      name: 'Big Onions (ලොකු ළූණු)',
      category: _catProduce,
      barcode: '479100000106',
      unit: 'kg',
      cost: 220.0,
      price: 260.0,
      stock: 20.0,
      lowAlert: 5.0,
    ),
    (
      name: 'Potatoes (අල)',
      category: _catProduce,
      barcode: '479100000107',
      unit: 'kg',
      cost: 260.0,
      price: 310.0,
      stock: 4.0, // Low stock for testing alerts
      lowAlert: 5.0,
    ),
    (
      name: 'Ceylon Tea Dust (තේ කොළ)',
      category: _catDrinks,
      barcode: '479100000108',
      unit: 'g',
      cost: 1.80,
      price: 2.20,
      stock: 5000.0,
      lowAlert: 1000.0,
    ),
    // Loose & Company-Packed Spices
    (
      name: 'Chili Powder Loose (මිරිස්කුඩු - ලූස්)',
      category: _catSpices,
      barcode: '479100000301',
      unit: 'kg',
      cost: 1450.0,
      price: 1700.0,
      stock: 8.0,
      lowAlert: 2.0,
    ),
    (
      name: 'Curry Powder Loose (තුනපහ - ලූස්)',
      category: _catSpices,
      barcode: '479100000302',
      unit: 'kg',
      cost: 1200.0,
      price: 1450.0,
      stock: 6.0,
      lowAlert: 1.5,
    ),
    (
      name: 'Wijaya Chili Powder 50g',
      category: _catSpices,
      barcode: '479100000303',
      unit: 'pcs',
      cost: 125.0,
      price: 150.0,
      stock: 24.0,
      lowAlert: 6.0,
    ),
    (
      name: 'Wijaya Chili Powder 100g',
      category: _catSpices,
      barcode: '479100000304',
      unit: 'pcs',
      cost: 245.0,
      price: 290.0,
      stock: 18.0,
      lowAlert: 5.0,
    ),
    (
      name: 'Wijaya Chili Powder 250g',
      category: _catSpices,
      barcode: '479100000305',
      unit: 'pcs',
      cost: 600.0,
      price: 700.0,
      stock: 10.0,
      lowAlert: 3.0,
    ),
    (
      name: 'Anchor Milk Powder 400g',
      category: _catDrinks,
      barcode: '479100000201',
      unit: 'pcs',
      cost: 1020.0,
      price: 1120.0,
      stock: 15.0,
      lowAlert: 5.0,
    ),
    (
      name: 'Sunlight Soap 115g',
      category: _catHousehold,
      barcode: '479100000202',
      unit: 'pcs',
      cost: 115.0,
      price: 135.0,
      stock: 36.0,
      lowAlert: 10.0,
    ),
    (
      name: 'Munchee Cream Cracker 190g',
      category: _catBakery,
      barcode: '479100000203',
      unit: 'pcs',
      cost: 185.0,
      price: 220.0,
      stock: 24.0,
      lowAlert: 6.0,
    ),
    (
      name: 'Prima KottuMee 80g',
      category: _catBakery,
      barcode: '479100000204',
      unit: 'pcs',
      cost: 110.0,
      price: 130.0,
      stock: 48.0,
      lowAlert: 10.0,
    ),
    (
      name: 'Fresh Eggs (බිත්තර)',
      category: _catProduce,
      barcode: '479100000205',
      unit: 'pcs',
      cost: 38.0,
      price: 45.0,
      stock: 60.0,
      lowAlert: 15.0,
    ),
    (
      name: 'Sandwich Bread (පාන්)',
      category: _catBakery,
      barcode: '479100000206',
      unit: 'pcs',
      cost: 140.0,
      price: 165.0,
      stock: 3.0, // Low stock for testing alerts
      lowAlert: 5.0,
    ),
    (
      name: 'Coca-Cola 1.5L',
      category: _catDrinks,
      barcode: '479100000207',
      unit: 'pcs',
      cost: 340.0,
      price: 400.0,
      stock: 12.0,
      lowAlert: 4.0,
    ),
    (
      name: 'Milo Packet 180ml',
      category: _catDrinks,
      barcode: '479100000208',
      unit: 'pcs',
      cost: 110.0,
      price: 130.0,
      stock: 0.0, // Out of stock for testing stock block
      lowAlert: 6.0,
    ),
  ];

  /// Inserts sample grocery categories and products that do not already exist
  /// (matched by barcode or name). Also assigns categories to matching existing
  /// sample products that do not yet have a category.
  /// Returns the number of newly added products.
  static Future<int> seed(AppDatabase db) async {
    const uuid = Uuid();
    int added = 0;

    await db.transaction(() async {
      // 1. Ensure sample categories exist
      final existingCats = await db.select(db.categories).get();
      final catIdByName = <String, String>{
        for (final c in existingCats) c.name.trim().toLowerCase(): c.id,
      };

      Future<String> ensureCategory(String name) async {
        final key = name.trim().toLowerCase();
        final existingId = catIdByName[key];
        if (existingId != null) return existingId;

        final id = uuid.v4();
        await db.into(db.categories).insert(
              CategoriesCompanion(
                id: Value(id),
                name: Value(name),
                createdAt: Value(DateTime.now()),
                isSynced: const Value(false),
              ),
            );
        catIdByName[key] = id;
        return id;
      }

      // 2. Seed products & backfill missing categoryId on existing sample items
      final existing = await db.select(db.products).get();
      final byBarcode = <String, Product>{};
      final byName = <String, Product>{};
      for (final p in existing) {
        if (p.barcode != null && p.barcode!.trim().isNotEmpty) {
          byBarcode[p.barcode!.trim().toLowerCase()] = p;
        }
        byName[p.name.trim().toLowerCase()] = p;
      }

      for (final s in _samples) {
        final catId = await ensureCategory(s.category);
        final match = byBarcode[s.barcode.toLowerCase()] ??
            byName[s.name.toLowerCase()];

        if (match != null) {
          if (match.categoryId == null) {
            await (db.update(db.products)..where((t) => t.id.equals(match.id)))
                .write(
              ProductsCompanion(
                categoryId: Value(catId),
                updatedAt: Value(DateTime.now()),
                isSynced: const Value(false),
              ),
            );
          }
          continue;
        }

        await db.productsDao.upsertProduct(
          ProductsCompanion(
            id: Value(uuid.v4()),
            categoryId: Value(catId),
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
    });

    return added;
  }
}
