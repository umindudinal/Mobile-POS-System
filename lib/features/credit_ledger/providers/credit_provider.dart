import 'package:drift/drift.dart' as drift;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/database/app_database.dart';
import '../../../core/database/database_provider.dart';

final customersListProvider = StreamProvider<List<Customer>>((ref) {
  final db = ref.watch(appDatabaseProvider);
  return db.customersDao.watchAllCustomers();
});

final customerByIdProvider =
    StreamProvider.family<Customer?, String>((ref, customerId) {
  final db = ref.watch(appDatabaseProvider);
  return db.customersDao.watchCustomerById(customerId);
});

final customerPaymentsProvider =
    StreamProvider.family<List<CreditPayment>, String>((ref, customerId) {
  final db = ref.watch(appDatabaseProvider);
  return db.customersDao.watchPaymentsForCustomer(customerId);
});

final customerCreditSalesProvider =
    StreamProvider.family<List<Sale>, String>((ref, customerId) {
  final db = ref.watch(appDatabaseProvider);
  return (db.select(db.sales)
        ..where((t) => t.customerId.equals(customerId))
        ..orderBy([(t) => drift.OrderingTerm.desc(t.createdAt)]))
      .watch();
});
