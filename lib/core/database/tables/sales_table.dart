import 'package:drift/drift.dart';
import 'customers_table.dart';

class Sales extends Table {
  TextColumn get id => text()(); // App-generated UUID
  TextColumn get billNumber => text().unique()(); // e.g., POS1-20261220-001
  TextColumn get customerId => text().nullable().references(Customers, #id)();
  RealColumn get subtotal => real()();
  RealColumn get discount => real().withDefault(const Constant(0.0))();
  RealColumn get totalAmount => real()();
  RealColumn get paidAmount => real()();
  TextColumn get paymentMethod => text()(); // cash, card, credit, qr
  TextColumn get status => text().withDefault(const Constant('completed'))();
  TextColumn get cashierId => text().nullable()();
  TextColumn get cashierName => text().nullable()();
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();
  BoolColumn get isSynced => boolean().withDefault(const Constant(false))();

  @override
  Set<Column> get primaryKey => {id};
}