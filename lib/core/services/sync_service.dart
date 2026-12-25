import 'package:drift/drift.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../database/app_database.dart';
import '../database/database_provider.dart';
import '../network/supabase_client.dart';

class SyncSummary {
  final int categories;
  final int products;
  final int customers;
  final int sales;
  final int saleItems;
  final int creditPayments;
  final int staffMembers;

  const SyncSummary({
    this.categories = 0,
    this.products = 0,
    this.customers = 0,
    this.sales = 0,
    this.saleItems = 0,
    this.creditPayments = 0,
    this.staffMembers = 0,
  });

  int get totalCount =>
      categories +
      products +
      customers +
      sales +
      saleItems +
      creditPayments +
      staffMembers;

  String get shortSummary {
    if (totalCount == 0) return 'All data is already up to date.';
    final parts = <String>[];
    if (products > 0) parts.add('$products products');
    if (customers > 0) parts.add('$customers customers');
    if (sales > 0) parts.add('$sales bills');
    if (creditPayments > 0) parts.add('$creditPayments payments');
    if (categories > 0) parts.add('$categories categories');
    if (staffMembers > 0) parts.add('$staffMembers staff');
    if (parts.isEmpty) return '$totalCount records';
    return parts.join(', ');
  }
}

class SyncStatusInfo {
  final int pendingCount;
  final DateTime? lastBackupAt;
  final DateTime? lastRestoreAt;

  const SyncStatusInfo({
    required this.pendingCount,
    this.lastBackupAt,
    this.lastRestoreAt,
  });
}

class SyncService {
  static const _kLastBackupAt = 'last_cloud_backup_at';
  static const _kLastRestoreAt = 'last_cloud_restore_at';

  final AppDatabase _db;
  final SupabaseClient _supabase;
  bool _isBusy = false;

  SyncService(this._db, this._supabase);

  bool get isBusy => _isBusy;

  String _requireUserId() {
    final userId = _supabase.auth.currentUser?.id;
    if (userId == null) {
      throw Exception('Sync කරන්න කලින් කරුණාකර Sign In වෙන්න.');
    }
    return userId;
  }

  Future<SyncStatusInfo> getStatus() async {
    final counts = await Future.wait([
      (_db.select(_db.categories)..where((t) => t.isSynced.equals(false)))
          .get()
          .then((r) => r.length),
      (_db.select(_db.products)..where((t) => t.isSynced.equals(false)))
          .get()
          .then((r) => r.length),
      (_db.select(_db.customers)..where((t) => t.isSynced.equals(false)))
          .get()
          .then((r) => r.length),
      (_db.select(_db.sales)..where((t) => t.isSynced.equals(false)))
          .get()
          .then((r) => r.length),
      (_db.select(_db.saleItems)..where((t) => t.isSynced.equals(false)))
          .get()
          .then((r) => r.length),
      (_db.select(_db.creditPayments)..where((t) => t.isSynced.equals(false)))
          .get()
          .then((r) => r.length),
      (_db.select(_db.staffMembers)..where((t) => t.isSynced.equals(false)))
          .get()
          .then((r) => r.length),
    ]);

    DateTime? lastBackup;
    DateTime? lastRestore;
    try {
      final prefs = await SharedPreferences.getInstance();
      final backupStr = prefs.getString(_kLastBackupAt);
      final restoreStr = prefs.getString(_kLastRestoreAt);
      if (backupStr != null) lastBackup = DateTime.tryParse(backupStr);
      if (restoreStr != null) lastRestore = DateTime.tryParse(restoreStr);
    } catch (_) {}

    return SyncStatusInfo(
      pendingCount: counts.fold(0, (a, b) => a + b),
      lastBackupAt: lastBackup,
      lastRestoreAt: lastRestore,
    );
  }

  /// Counts all records currently stored in the local SQLite database.
  Future<int> getTotalLocalRecordCount() async {
    final counts = await Future.wait([
      _db.select(_db.categories).get().then((r) => r.length),
      _db.select(_db.products).get().then((r) => r.length),
      _db.select(_db.customers).get().then((r) => r.length),
      _db.select(_db.sales).get().then((r) => r.length),
      _db.select(_db.saleItems).get().then((r) => r.length),
      _db.select(_db.creditPayments).get().then((r) => r.length),
      _db.select(_db.staffMembers).get().then((r) => r.length),
    ]);
    return counts.fold<int>(0, (a, b) => a + b);
  }

  /// Clears all local shop data atomically (child tables first for FK safety)
  /// and removes backup/restore timestamp metadata.
  Future<void> clearAllLocalData() async {
    await _db.transaction(() async {
      await _db.delete(_db.creditPayments).go();
      await _db.delete(_db.saleItems).go();
      await _db.delete(_db.sales).go();
      await _db.delete(_db.products).go();
      await _db.delete(_db.customers).go();
      await _db.delete(_db.categories).go();
      await _db.delete(_db.staffMembers).go();
    });

    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_kLastBackupAt);
      await prefs.remove(_kLastRestoreAt);
    } catch (_) {}
  }

  /// Uploads unsynced local records (or ALL records when [forceAll] is true)
  /// to Supabase under the current authenticated user's `user_id`.
  Future<SyncSummary> syncAll({bool forceAll = false}) async {
    if (_isBusy) return const SyncSummary();
    final userId = _requireUserId();

    _isBusy = true;
    try {
      final catCount = await _syncCategories(userId, forceAll: forceAll);
      final prodCount = await _syncProducts(userId, forceAll: forceAll);
      final custCount = await _syncCustomers(userId, forceAll: forceAll);
      final salesCount = await _syncSales(userId, forceAll: forceAll);
      final itemsCount = await _syncSaleItems(userId, forceAll: forceAll);
      final payCount = await _syncCreditPayments(userId, forceAll: forceAll);
      final staffCount = await _syncStaffMembers(userId, forceAll: forceAll);

      try {
        final prefs = await SharedPreferences.getInstance();
        await prefs.setString(_kLastBackupAt, DateTime.now().toIso8601String());
      } catch (_) {}

      return SyncSummary(
        categories: catCount,
        products: prodCount,
        customers: custCount,
        sales: salesCount,
        saleItems: itemsCount,
        creditPayments: payCount,
        staffMembers: staffCount,
      );
    } finally {
      _isBusy = false;
    }
  }

  /// Downloads all cloud records belonging to the current authenticated user
  /// and restores them into the local Drift SQLite database inside a transaction.
  ///
  /// When [replaceLocal] is true, existing local rows are cleared first inside
  /// the same atomic transaction (ideal for restoring onto a fresh/reset phone).
  Future<SyncSummary> restoreFromCloud({bool replaceLocal = false}) async {
    if (_isBusy) return const SyncSummary();
    final userId = _requireUserId();

    _isBusy = true;
    try {
      final results = await Future.wait([
        _supabase.from('categories').select().eq('user_id', userId),
        _supabase.from('products').select().eq('user_id', userId),
        _supabase.from('customers').select().eq('user_id', userId),
        _supabase.from('sales').select().eq('user_id', userId),
        _supabase.from('sale_items').select().eq('user_id', userId),
        _supabase.from('credit_payments').select().eq('user_id', userId),
      ]);

      // Fetch staff_members safely (graceful fallback if schema migration not yet run)
      List<Map<String, dynamic>> staffRows = const [];
      try {
        final rawStaff = await _supabase
            .from('staff_members')
            .select()
            .eq('user_id', userId);
        staffRows = List<Map<String, dynamic>>.from(rawStaff as List);
      } catch (_) {
        staffRows = const [];
      }

      final catRows = List<Map<String, dynamic>>.from(results[0] as List);
      final prodRows = List<Map<String, dynamic>>.from(results[1] as List);
      final custRows = List<Map<String, dynamic>>.from(results[2] as List);
      final saleRows = List<Map<String, dynamic>>.from(results[3] as List);
      final itemRows = List<Map<String, dynamic>>.from(results[4] as List);
      final payRows = List<Map<String, dynamic>>.from(results[5] as List);

      await _db.transaction(() async {
        if (replaceLocal) {
          // Delete child tables before parent tables to satisfy FK constraints
          await _db.delete(_db.creditPayments).go();
          await _db.delete(_db.saleItems).go();
          await _db.delete(_db.sales).go();
          await _db.delete(_db.products).go();
          await _db.delete(_db.customers).go();
          await _db.delete(_db.categories).go();
          await _db.delete(_db.staffMembers).go();
        }

        // Insert staff members
        for (final row in staffRows) {
          await _db.into(_db.staffMembers).insertOnConflictUpdate(
                StaffMembersCompanion(
                  id: Value(row['id'] as String),
                  name: Value((row['name'] as String?) ?? ''),
                  pinHash: Value((row['pin_hash'] as String?) ?? ''),
                  isActive: Value(_toBool(row['is_active'], true)),
                  createdAt: Value(_toDateTime(row['created_at'])),
                  isSynced: const Value(true),
                ),
              );
        }

        // Insert parent tables first to satisfy FK constraints
        for (final row in catRows) {
          await _db.into(_db.categories).insertOnConflictUpdate(
                CategoriesCompanion(
                  id: Value(row['id'] as String),
                  name: Value((row['name'] as String?) ?? ''),
                  createdAt: Value(_toDateTime(row['created_at'])),
                  isSynced: const Value(true),
                ),
              );
        }

        for (final row in prodRows) {
          await _db.into(_db.products).insertOnConflictUpdate(
                ProductsCompanion(
                  id: Value(row['id'] as String),
                  categoryId: Value(row['category_id'] as String?),
                  name: Value((row['name'] as String?) ?? ''),
                  barcode: Value(row['barcode'] as String?),
                  unit: Value((row['unit'] as String?) ?? 'pcs'),
                  costPrice: Value(_toDouble(row['cost_price'])),
                  sellingPrice: Value(_toDouble(row['selling_price'])),
                  stockQty: Value(_toDouble(row['stock_qty'])),
                  lowStockAlert: Value(_toDouble(row['low_stock_alert'], 5.0)),
                  isActive: Value(_toBool(row['is_active'], true)),
                  updatedAt: Value(_toDateTime(row['updated_at'])),
                  isSynced: const Value(true),
                ),
              );
        }

        for (final row in custRows) {
          await _db.into(_db.customers).insertOnConflictUpdate(
                CustomersCompanion(
                  id: Value(row['id'] as String),
                  name: Value((row['name'] as String?) ?? ''),
                  phone: Value(row['phone'] as String?),
                  creditBalance: Value(_toDouble(row['credit_balance'])),
                  createdAt: Value(_toDateTime(row['created_at'])),
                  isSynced: const Value(true),
                ),
              );
        }

        for (final row in saleRows) {
          await _db.into(_db.sales).insertOnConflictUpdate(
                SalesCompanion(
                  id: Value(row['id'] as String),
                  billNumber: Value((row['bill_number'] as String?) ?? ''),
                  customerId: Value(row['customer_id'] as String?),
                  subtotal: Value(_toDouble(row['subtotal'])),
                  discount: Value(_toDouble(row['discount'])),
                  totalAmount: Value(_toDouble(row['total_amount'])),
                  paidAmount: Value(_toDouble(row['paid_amount'])),
                  paymentMethod:
                      Value((row['payment_method'] as String?) ?? 'cash'),
                  status: Value((row['status'] as String?) ?? 'completed'),
                  cashierId: Value(row['cashier_id'] as String?),
                  cashierName: Value(row['cashier_name'] as String?),
                  createdAt: Value(_toDateTime(row['created_at'])),
                  isSynced: const Value(true),
                ),
              );
        }

        for (final row in itemRows) {
          await _db.into(_db.saleItems).insertOnConflictUpdate(
                SaleItemsCompanion(
                  id: Value(row['id'] as String),
                  saleId: Value(row['sale_id'] as String),
                  productId: Value(row['product_id'] as String?),
                  productName: Value((row['product_name'] as String?) ?? ''),
                  unitPrice: Value(_toDouble(row['unit_price'])),
                  costPrice: Value(_toDouble(row['cost_price'])),
                  qty: Value(_toDouble(row['qty'])),
                  totalPrice: Value(_toDouble(row['total_price'])),
                  isSynced: const Value(true),
                ),
              );
        }

        for (final row in payRows) {
          await _db.into(_db.creditPayments).insertOnConflictUpdate(
                CreditPaymentsCompanion(
                  id: Value(row['id'] as String),
                  customerId: Value(row['customer_id'] as String),
                  amount: Value(_toDouble(row['amount'])),
                  note: Value(row['note'] as String?),
                  createdAt: Value(_toDateTime(row['created_at'])),
                  isSynced: const Value(true),
                ),
              );
        }
      });

      try {
        final prefs = await SharedPreferences.getInstance();
        await prefs.setString(
          _kLastRestoreAt,
          DateTime.now().toIso8601String(),
        );
      } catch (_) {}

      return SyncSummary(
        categories: catRows.length,
        products: prodRows.length,
        customers: custRows.length,
        sales: saleRows.length,
        saleItems: itemRows.length,
        creditPayments: payRows.length,
        staffMembers: staffRows.length,
      );
    } finally {
      _isBusy = false;
    }
  }

  Future<int> _syncCategories(String userId, {required bool forceAll}) async {
    final query = _db.select(_db.categories);
    if (!forceAll) query.where((t) => t.isSynced.equals(false));
    final rows = await query.get();

    for (final c in rows) {
      await _supabase.from('categories').upsert({
        'id': c.id,
        'user_id': userId,
        'name': c.name,
        'created_at': c.createdAt.toIso8601String(),
      });

      await (_db.update(_db.categories)..where((t) => t.id.equals(c.id))).write(
        const CategoriesCompanion(isSynced: Value(true)),
      );
    }
    return rows.length;
  }

  Future<int> _syncProducts(String userId, {required bool forceAll}) async {
    final query = _db.select(_db.products);
    if (!forceAll) query.where((t) => t.isSynced.equals(false));
    final rows = await query.get();

    for (final p in rows) {
      await _supabase.from('products').upsert({
        'id': p.id,
        'user_id': userId,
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
    return rows.length;
  }

  Future<int> _syncCustomers(String userId, {required bool forceAll}) async {
    final query = _db.select(_db.customers);
    if (!forceAll) query.where((t) => t.isSynced.equals(false));
    final rows = await query.get();

    for (final c in rows) {
      await _supabase.from('customers').upsert({
        'id': c.id,
        'user_id': userId,
        'name': c.name,
        'phone': c.phone,
        'credit_balance': c.creditBalance,
        'created_at': c.createdAt.toIso8601String(),
      });

      await (_db.update(_db.customers)..where((t) => t.id.equals(c.id))).write(
        const CustomersCompanion(isSynced: Value(true)),
      );
    }
    return rows.length;
  }

  Future<int> _syncSales(String userId, {required bool forceAll}) async {
    final query = _db.select(_db.sales);
    if (!forceAll) query.where((t) => t.isSynced.equals(false));
    final rows = await query.get();

    for (final s in rows) {
      final basePayload = <String, dynamic>{
        'id': s.id,
        'user_id': userId,
        'bill_number': s.billNumber,
        'customer_id': s.customerId,
        'subtotal': s.subtotal,
        'discount': s.discount,
        'total_amount': s.totalAmount,
        'paid_amount': s.paidAmount,
        'payment_method': s.paymentMethod,
        'status': s.status,
        'created_at': s.createdAt.toIso8601String(),
      };
      try {
        await _supabase.from('sales').upsert({
          ...basePayload,
          'cashier_id': s.cashierId,
          'cashier_name': s.cashierName,
        });
      } catch (e) {
        final msg = e.toString();
        if (msg.contains('cashier_id') ||
            msg.contains('cashier_name') ||
            msg.contains('PGRST204') ||
            msg.contains('42703')) {
          await _supabase.from('sales').upsert(basePayload);
        } else {
          rethrow;
        }
      }

      await (_db.update(_db.sales)..where((t) => t.id.equals(s.id))).write(
        const SalesCompanion(isSynced: Value(true)),
      );
    }
    return rows.length;
  }

  Future<int> _syncStaffMembers(String userId, {required bool forceAll}) async {
    final query = _db.select(_db.staffMembers);
    if (!forceAll) query.where((t) => t.isSynced.equals(false));
    final rows = await query.get();
    if (rows.isEmpty) return 0;

    try {
      for (final m in rows) {
        await _supabase.from('staff_members').upsert({
          'id': m.id,
          'user_id': userId,
          'name': m.name,
          'pin_hash': m.pinHash,
          'is_active': m.isActive,
          'created_at': m.createdAt.toIso8601String(),
        });

        await (_db.update(_db.staffMembers)..where((t) => t.id.equals(m.id)))
            .write(const StaffMembersCompanion(isSynced: Value(true)));
      }
      return rows.length;
    } catch (e) {
      final msg = e.toString();
      if (msg.contains('staff_members') &&
          (msg.contains('PGRST205') ||
              msg.contains('42P01') ||
              msg.contains('does not exist'))) {
        // Cloud table not created yet — keep unsynced so it uploads once SQL is run
        return 0;
      }
      rethrow;
    }
  }

  Future<int> _syncSaleItems(String userId, {required bool forceAll}) async {
    final query = _db.select(_db.saleItems);
    if (!forceAll) query.where((t) => t.isSynced.equals(false));
    final rows = await query.get();

    for (final item in rows) {
      await _supabase.from('sale_items').upsert({
        'id': item.id,
        'user_id': userId,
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
    return rows.length;
  }

  Future<int> _syncCreditPayments(
    String userId, {
    required bool forceAll,
  }) async {
    final query = _db.select(_db.creditPayments);
    if (!forceAll) query.where((t) => t.isSynced.equals(false));
    final rows = await query.get();

    for (final cp in rows) {
      await _supabase.from('credit_payments').upsert({
        'id': cp.id,
        'user_id': userId,
        'customer_id': cp.customerId,
        'amount': cp.amount,
        'note': cp.note,
        'created_at': cp.createdAt.toIso8601String(),
      });

      await (_db.update(_db.creditPayments)..where((t) => t.id.equals(cp.id)))
          .write(const CreditPaymentsCompanion(isSynced: Value(true)));
    }
    return rows.length;
  }

  static double _toDouble(dynamic value, [double fallback = 0.0]) {
    if (value == null) return fallback;
    if (value is num) return value.toDouble();
    if (value is String) return double.tryParse(value) ?? fallback;
    return fallback;
  }

  static DateTime _toDateTime(dynamic value) {
    if (value is DateTime) return value;
    if (value is String) return DateTime.tryParse(value) ?? DateTime.now();
    return DateTime.now();
  }

  static bool _toBool(dynamic value, [bool fallback = true]) {
    if (value is bool) return value;
    if (value is int) return value != 0;
    return fallback;
  }
}

final syncServiceProvider = Provider<SyncService>((ref) {
  final db = ref.watch(appDatabaseProvider);
  final supabase = ref.watch(supabaseClientProvider);
  return SyncService(db, supabase);
});

final syncStatusProvider = FutureProvider.autoDispose<SyncStatusInfo>((ref) {
  return ref.watch(syncServiceProvider).getStatus();
});
