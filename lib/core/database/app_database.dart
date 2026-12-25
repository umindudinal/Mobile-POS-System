import 'package:drift/drift.dart';

import 'connection/connection.dart';
import 'daos/customers_dao.dart';
import 'daos/products_dao.dart';
import 'daos/sales_dao.dart';
import 'daos/staff_dao.dart';
import 'tables/categories_table.dart';
import 'tables/credit_payments_table.dart';
import 'tables/customers_table.dart';
import 'tables/products_table.dart';
import 'tables/sale_items_table.dart';
import 'tables/sales_table.dart';
import 'tables/staff_members_table.dart';

part 'app_database.g.dart';

@DriftDatabase(
  tables: [
    Categories,
    Products,
    Customers,
    Sales,
    SaleItems,
    CreditPayments,
    StaffMembers,
  ],
  daos: [ProductsDao, SalesDao, CustomersDao, StaffDao],
)
class AppDatabase extends _$AppDatabase {
  AppDatabase() : super(openAppDatabaseConnection());

  @override
  int get schemaVersion => 2;

  @override
  MigrationStrategy get migration {
    return MigrationStrategy(
      onCreate: (Migrator m) async {
        await m.createAll();
      },
      onUpgrade: (Migrator m, int from, int to) async {
        if (from < 2) {
          await m.createTable(staffMembers);
          await m.addColumn(sales, sales.cashierId);
          await m.addColumn(sales, sales.cashierName);
        }
      },
      beforeOpen: (details) async {
        await customStatement('PRAGMA foreign_keys = ON');
      },
    );
  }
}
