import 'package:drift/drift.dart';
import 'sales_table.dart';
import 'products_table.dart';

class SaleItems extends Table {
  TextColumn get id => text()();
  TextColumn get saleId => text().references(Sales, #id, onDelete: KeyAction.cascade)();
  TextColumn get productId => text().nullable().references(Products, #id)();
  TextColumn get productName => text()();
  RealColumn get unitPrice => real()();
  RealColumn get costPrice => real()();
  RealColumn get qty => real()(); // Supports decimals like 0.250 kg
  RealColumn get totalPrice => real()();
  BoolColumn get isSynced => boolean().withDefault(const Constant(false))();

  @override
  Set<Column> get primaryKey => {id};
}