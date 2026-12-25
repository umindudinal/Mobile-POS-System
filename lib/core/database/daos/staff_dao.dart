import 'package:drift/drift.dart';
import '../app_database.dart';
import '../tables/staff_members_table.dart';

part 'staff_dao.g.dart';

@DriftAccessor(tables: [StaffMembers])
class StaffDao extends DatabaseAccessor<AppDatabase> with _$StaffDaoMixin {
  StaffDao(super.db);

  Stream<List<StaffMember>> watchAllStaff() {
    return (select(staffMembers)
          ..orderBy([(t) => OrderingTerm.asc(t.createdAt)]))
        .watch();
  }

  Future<List<StaffMember>> getAllStaff() {
    return (select(staffMembers)
          ..orderBy([(t) => OrderingTerm.asc(t.createdAt)]))
        .get();
  }

  Future<void> upsertStaff(StaffMembersCompanion entry) {
    return into(staffMembers).insertOnConflictUpdate(entry);
  }

  Future<void> deleteStaff(String id) {
    return (delete(staffMembers)..where((t) => t.id.equals(id))).go();
  }
}
