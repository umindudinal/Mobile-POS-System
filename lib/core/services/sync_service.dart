import 'package:drift/drift.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../database/app_database.dart';
import '../database/database_provider.dart';
import '../network/supabase_client.dart';

class SyncService {
  final AppDatabase _db;
  final SupabaseClient _supabase;
  bool _isSyncing = false;

  SyncService(this._db, this._supabase);

  Future<void> syncAll() async {
    if (_isSyncing) return;
    _isSyncing = true;

    try {
      await _syncProducts();
      await _syncCustomers();
      await _syncSales();
      await _syncSaleItems();
    } finally {
      _isSyncing = false;
    }
  }

  Future<void> _syncProducts() async {
    final unsynced = await (_db.select(_db.products)
          ..where((t) => t.isSynced.equals(false)))
        .get();

    for (final p in unsynced) {
      await _supabase.from('products').upsert({
        'id': p.id,
        'category_id': p.categoryId,
        'name': p.name,
        'barcode': p.barcode,
        'unit': p.unit,
        'cost_price': p.costPrice,
        'selling_price': p.sellingPrice,
        'stock_qty': p.stockQty,
        'low_stock_alert': p.lowStockAlert,
        'is_active': p.isActive,
        'updated_at': p.updatedAt.toIso8601String(),
      });

      await (_db.update(_db.products)..where((t) => t.id.equals(p.id))).write(
        const ProductsCompanion(isSynced: Value(true)),
      );
    }
  }

  Future<void> _syncCustomers() async {
    final unsynced = await (_db.select(_db.customers)
          ..where((t) => t.isSynced.equals(false)))
        .get();

    for (final c in unsynced) {
      await _supabase.from('customers').upsert({
        'id': c.id,
        'name': c.name,
        'phone': c.phone,
        'credit_balance': c.creditBalance,
        'created_at': c.createdAt.toIso8601String(),
      });

      await (_db.update(_db.customers)..where((t) => t.id.equals(c.id))).write(
        const CustomersCompanion(isSynced: Value(true)),
      );
    }
  }

  Future<void> _syncSales() async {
    final unsynced = await (_db.select(_db.sales)
          ..where((t) => t.isSynced.equals(false)))
        .get();

    for (final s in unsynced) {
      await _supabase.from('sales').upsert({
        'id': s.id,
        'bill_number': s.billNumber,
        'customer_id': s.customerId,
        'subtotal': s.subtotal,
        'discount': s.discount,
        'total_amount': s.totalAmount,
        'paid_amount': s.paidAmount,
        'payment_method': s.paymentMethod,
        'status': s.status,
        'created_at': s.createdAt.toIso8601String(),
      });

      await (_db.update(_db.sales)..where((t) => t.id.equals(s.id))).write(
        const SalesCompanion(isSynced: Value(true)),
      );
    }
  }

  Future<void> _syncSaleItems() async {
    final unsynced = await (_db.select(_db.saleItems)
          ..where((t) => t.isSynced.equals(false)))
        .get();

    for (final item in unsynced) {
      await _supabase.from('sale_items').upsert({
        'id': item.id,
        'sale_id': item.saleId,
        'product_id': item.productId,
        'product_name': item.productName,
        'unit_price': item.unitPrice,
        'cost_price': item.costPrice,
        'qty': item.qty,
        'total_price': item.totalPrice,
      });

      await (_db.update(_db.saleItems)..where((t) => t.id.equals(item.id)))
          .write(const SaleItemsCompanion(isSynced: Value(true)));
    }
  }
}

final syncServiceProvider = Provider<SyncService>((ref) {
  final db = ref.watch(appDatabaseProvider);
  final supabase = ref.watch(supabaseClientProvider);
  return SyncService(db, supabase);
});