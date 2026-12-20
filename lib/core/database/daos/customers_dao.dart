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
        creditBalance: Value(openingBalance),
        createdAt: Value(DateTime.now()),
        isSynced: const Value(false),
      ),
    );
  }

  Future<void> recordCreditPayment({
    required String customerId,
    required double amount,
    String? note,
  }) async {
    await transaction(() async {
      // 1. Payment record එක save කරනවා
      await into(creditPayments).insert(
        CreditPaymentsCompanion(
          id: Value(const Uuid().v4()),
          customerId: Value(customerId),
          amount: Value(amount),
          note: Value(note),
          createdAt: Value(DateTime.now()),
          isSynced: const Value(false),
        ),
      );

      // 2. Customer ගේ ණය balance එකෙන් ගෙවපු ගාණ අඩු කරනවා
      final existing = await (select(customers)
            ..where((t) => t.id.equals(customerId)))
          .getSingleOrNull();
      if (existing != null) {
        final newBalance = (existing.creditBalance - amount).clamp(0.0, double.infinity);
        await (update(customers)..where((t) => t.id.equals(customerId))).write(
          CustomersCompanion(
            creditBalance: Value(newBalance),
            isSynced: const Value(false),
          ),
        );
      }
    });
  }
}