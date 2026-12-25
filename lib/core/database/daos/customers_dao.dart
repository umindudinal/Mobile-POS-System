import 'package:drift/drift.dart';
import 'package:uuid/uuid.dart';
import '../app_database.dart';
import '../tables/customers_table.dart';
import '../tables/credit_payments_table.dart';

part 'customers_dao.g.dart';

@DriftAccessor(tables: [Customers, CreditPayments])
class CustomersDao extends DatabaseAccessor<AppDatabase>
    with _$CustomersDaoMixin {
  CustomersDao(super.db);

  Stream<List<Customer>> watchAllCustomers() {
    return (select(customers)
          ..orderBy([
            (t) => OrderingTerm.desc(t.creditBalance),
            (t) => OrderingTerm.asc(t.name),
          ]))
        .watch();
  }

  Stream<Customer?> watchCustomerById(String customerId) {
    return (select(customers)..where((t) => t.id.equals(customerId)))
        .watchSingleOrNull();
  }

  Stream<List<CreditPayment>> watchPaymentsForCustomer(String customerId) {
    return (select(creditPayments)
          ..where((t) => t.customerId.equals(customerId))
          ..orderBy([(t) => OrderingTerm.desc(t.createdAt)]))
        .watch();
  }

  Future<void> addCustomer({
    required String name,
    String? phone,
    double openingBalance = 0.0,
  }) async {
    await into(customers).insert(
      CustomersCompanion(
        id: Value(const Uuid().v4()),
        name: Value(name),
        phone: Value(phone),
        creditBalance: Value(openingBalance < 0 ? 0.0 : openingBalance),
        createdAt: Value(DateTime.now()),
        isSynced: const Value(false),
      ),
    );
  }

  Future<void> updateCustomer({
    required String id,
    required String name,
    String? phone,
  }) async {
    await (update(customers)..where((t) => t.id.equals(id))).write(
      CustomersCompanion(
        name: Value(name),
        phone: Value(phone),
        isSynced: const Value(false),
      ),
    );
  }

  /// Safely deletes a settled customer (balance == 0), detaching any historical
  /// sales first so SQLite foreign key constraints remain intact.
  Future<void> deleteCustomer(String customerId) async {
    await transaction(() async {
      final existing = await (select(customers)
            ..where((t) => t.id.equals(customerId)))
          .getSingleOrNull();
      if (existing == null) return;
      if (existing.creditBalance > 0.009) {
        throw StateError(
          'Cannot delete customer with an outstanding credit balance.',
        );
      }

      await (db.update(db.sales)
            ..where((t) => t.customerId.equals(customerId)))
          .write(
        const SalesCompanion(
          customerId: Value(null),
          isSynced: Value(false),
        ),
      );
      await (delete(creditPayments)
            ..where((t) => t.customerId.equals(customerId)))
          .go();
      await (delete(customers)..where((t) => t.id.equals(customerId))).go();
    });
  }

  Future<void> recordCreditPayment({
    required String customerId,
    required double amount,
    String? note,
  }) async {
    if (amount <= 0) return;

    await transaction(() async {
      final existing = await (select(customers)
            ..where((t) => t.id.equals(customerId)))
          .getSingleOrNull();
      if (existing == null) return;

      final appliedAmount =
          amount > existing.creditBalance ? existing.creditBalance : amount;
      if (appliedAmount <= 0) return;

      // 1. Save payment record
      await into(creditPayments).insert(
        CreditPaymentsCompanion(
          id: Value(const Uuid().v4()),
          customerId: Value(customerId),
          amount: Value(appliedAmount),
          note: Value(note),
          createdAt: Value(DateTime.now()),
          isSynced: const Value(false),
        ),
      );

      // 2. Deduct paid amount from customer's credit balance
      final newBalance =
          (existing.creditBalance - appliedAmount).clamp(0.0, double.infinity);
      final cleanedBalance = newBalance < 0.005 ? 0.0 : newBalance;
      await (update(customers)..where((t) => t.id.equals(customerId))).write(
        CustomersCompanion(
          creditBalance: Value(cleanedBalance),
          isSynced: const Value(false),
        ),
      );
    });
  }
}
