import 'package:drift/drift.dart';

class StaffMembers extends Table {
  TextColumn get id => text()(); // App-generated UUID
  TextColumn get name => text()();
  TextColumn get pinHash => text()(); // Salted hash of 4-digit Cashier PIN
  BoolColumn get isActive => boolean().withDefault(const Constant(true))();
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();
  BoolColumn get isSynced => boolean().withDefault(const Constant(false))();

  @override
  Set<Column> get primaryKey => {id};
}
