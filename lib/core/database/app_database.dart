import 'package:drift/drift.dart';

import 'connection/connection.dart';
import 'daos/customers_dao.dart';
import 'daos/products_dao.dart';
import 'daos/sales_dao.dart';
import 'tables/categories_table.dart';
import 'tables/credit_payments_table.dart';
import 'tables/customers_table.dart';
import 'tables/products_table.dart';
import 'tables/sale_items_table.dart';
import 'tables/sales_table.dart';

part 'app_database.g.dart';

@DriftDatabase(
  tables: [
    Categories,
    Products,
    Customers,
    Sales,
    SaleItems,
    CreditPayments,
  ],
  daos: [ProductsDao, SalesDao, CustomersDao],
)
class AppDatabase extends _$AppDatabase {
  AppDatabase() : super(openAppDatabaseConnection());

  @override
  int get schemaVersion => 1;

  @override
  MigrationStrategy get migration {
    return MigrationStrategy(
      onCreate: (Migrator m) async {
        await m.createAll();
      },
      beforeOpen: (details) async {
        await customStatement('PRAGMA foreign_keys = ON');
      },
    );
  }
}
