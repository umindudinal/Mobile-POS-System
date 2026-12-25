// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'staff_dao.dart';

// ignore_for_file: type=lint
mixin _$StaffDaoMixin on DatabaseAccessor<AppDatabase> {
  $StaffMembersTable get staffMembers => attachedDatabase.staffMembers;
  StaffDaoManager get managers => StaffDaoManager(this);
}

class StaffDaoManager {
  final _$StaffDaoMixin _db;
  StaffDaoManager(this._db);
  $$StaffMembersTableTableManager get staffMembers =>
      $$StaffMembersTableTableManager(_db.attachedDatabase, _db.staffMembers);
}
