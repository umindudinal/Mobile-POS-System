import 'dart:convert';
import 'package:drift/drift.dart' as drift;
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/legacy.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';
import '../../../core/database/app_database.dart';
import '../../../core/database/daos/staff_dao.dart';
import '../../../core/database/database_provider.dart';
import '../../../core/services/sync_service.dart';
import 'owner_pin_provider.dart';

bool _isFlutterWidgetTestEnvironment() {
  try {
    return WidgetsBinding.instance.runtimeType
        .toString()
        .contains('TestWidgetsFlutterBinding');
  } catch (_) {
    // Pure Dart unit test without WidgetsFlutterBinding initialized
    return true;
  }
}

/// Provides the Drift [StaffDao] backed by SQLite in production/debug apps.
/// Returns `null` automatically inside headless Flutter tests (unless
/// explicitly overridden with a test database) so tests never hang waiting
/// for native `path_provider` / SQLite isolates.
final staffDaoProvider = Provider<StaffDao?>((ref) {
  if (_isFlutterWidgetTestEnvironment()) return null;
  return ref.watch(appDatabaseProvider).staffDao;
});

/// Represents an individual shop cashier profile created by the Owner.
/// Persisted in Drift SQLite (`StaffMembers` table) and synced to Supabase
/// (`staff_members` table), with a SharedPreferences fallback for tests.
class StaffCashier {
  final String id;
  final String name;
  final String pinHash;
  final bool isActive;
  final DateTime createdAt;

  const StaffCashier({
    required this.id,
    required this.name,
    required this.pinHash,
    this.isActive = true,
    required this.createdAt,
  });

  factory StaffCashier.fromDb(StaffMember row) {
    return StaffCashier(
      id: row.id,
      name: row.name,
      pinHash: row.pinHash,
      isActive: row.isActive,
      createdAt: row.createdAt,
    );
  }

  StaffMembersCompanion toCompanion({bool isSynced = false}) {
    return StaffMembersCompanion(
      id: drift.Value(id),
      name: drift.Value(name),
      pinHash: drift.Value(pinHash),
      isActive: drift.Value(isActive),
      createdAt: drift.Value(createdAt),
      isSynced: drift.Value(isSynced),
    );
  }

  StaffCashier copyWith({
    String? name,
    String? pinHash,
    bool? isActive,
  }) {
    return StaffCashier(
      id: id,
      name: name ?? this.name,
      pinHash: pinHash ?? this.pinHash,
      isActive: isActive ?? this.isActive,
      createdAt: createdAt,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'pinHash': pinHash,
        'isActive': isActive,
        'createdAt': createdAt.toIso8601String(),
      };

  factory StaffCashier.fromJson(Map<String, dynamic> json) {
    return StaffCashier(
      id: json['id'] as String? ?? const Uuid().v4(),
      name: (json['name'] as String? ?? '').trim(),
      pinHash: json['pinHash'] as String? ?? '',
      isActive: json['isActive'] as bool? ?? true,
      createdAt: DateTime.tryParse(json['createdAt'] as String? ?? '') ??
          DateTime.now(),
    );
  }
}

class StaffCashiersState {
  final List<StaffCashier> cashiers;
  final String? activeCashierId;

  const StaffCashiersState({
    this.cashiers = const [],
    this.activeCashierId,
  });

  List<StaffCashier> get activeCashiers =>
      cashiers.where((c) => c.isActive).toList();

  /// Currently selected active cashier, or `null` if none is assigned/active.
  StaffCashier? get activeCashier {
    if (activeCashierId == null) return null;
    for (final c in cashiers) {
      if (c.id == activeCashierId && c.isActive) return c;
    }
    return null;
  }

  StaffCashiersState copyWith({
    List<StaffCashier>? cashiers,
    String? activeCashierId,
    bool clearActiveCashier = false,
  }) {
    return StaffCashiersState(
      cashiers: cashiers ?? this.cashiers,
      activeCashierId: clearActiveCashier
          ? null
          : (activeCashierId ?? this.activeCashierId),
    );
  }
}

class StaffCashiersNotifier extends StateNotifier<StaffCashiersState> {
  static const _kCashiersJson = 'staff_cashiers_v1';
  static const _kActiveCashierId = 'staff_active_cashier_id_v1';

  final Ref? _ref;
  bool _hasUserModified = false;

  StaffCashiersNotifier([this._ref]) : super(const StaffCashiersState()) {
    load();
  }

  StaffDao? _tryReadDao() {
    final r = _ref;
    if (r == null) return null;
    try {
      return r.read(staffDaoProvider);
    } catch (_) {
      return null;
    }
  }

  void _invalidateSync() {
    try {
      _ref?.invalidate(syncStatusProvider);
    } catch (_) {}
  }

  /// Loads staff profiles from SQLite `StaffMembers` table (migrating any
  /// legacy SharedPreferences entries into SQLite automatically).
  Future<void> load({bool force = false}) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      if (_hasUserModified && !force) return;
      final savedActiveId = prefs.getString(_kActiveCashierId);

      // 1. Primary source: Drift SQLite `StaffMembers` table
      List<StaffCashier>? dbList;
      final dao = _tryReadDao();
      if (dao != null) {
        try {
          final rows = await dao.getAllStaff();
          dbList = rows.map(StaffCashier.fromDb).toList();
        } catch (_) {
          dbList = null;
        }
      }

      // 2. Fallback / one-time migration from SharedPreferences
      List<StaffCashier> list = dbList ?? const [];
      if (list.isEmpty) {
        final raw = prefs.getString(_kCashiersJson);
        if (raw != null && raw.isNotEmpty) {
          final decoded = jsonDecode(raw);
          if (decoded is List) {
            list = decoded
                .whereType<Map>()
                .map(
                  (e) => StaffCashier.fromJson(Map<String, dynamic>.from(e)),
                )
                .where((c) => c.name.isNotEmpty && c.pinHash.isNotEmpty)
                .toList();

            // Migrate into SQLite so Cloud Sync backs them up too
            if (dao != null && dbList != null && list.isNotEmpty) {
              for (final c in list) {
                try {
                  await dao.upsertStaff(c.toCompanion(isSynced: false));
                } catch (_) {}
              }
              _invalidateSync();
            }
          }
        }
      }

      if (!mounted) return;
      if (_hasUserModified && !force) return;

      String? validActiveId;
      if (savedActiveId != null &&
          list.any((c) => c.id == savedActiveId && c.isActive)) {
        validActiveId = savedActiveId;
      }

      state = StaffCashiersState(
        cashiers: list,
        activeCashierId: validActiveId,
      );
    } catch (_) {}
  }

  /// Reloads cashiers directly from SQLite (e.g., right after Cloud Restore).
  Future<void> reloadFromDatabase() async {
    _hasUserModified = false;
    await load(force: true);
  }

  Future<void> _persistPrefs(StaffCashiersState next) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        _kCashiersJson,
        jsonEncode(next.cashiers.map((c) => c.toJson()).toList()),
      );
      if (next.activeCashierId != null) {
        await prefs.setString(_kActiveCashierId, next.activeCashierId!);
      } else {
        await prefs.remove(_kActiveCashierId);
      }
    } catch (_) {}
  }

  /// Checks whether [pin] collides with any other cashier's PIN.
  bool isPinUsedByOtherCashier(String pin, {String? excludeCashierId}) {
    final hash = OwnerPinNotifier.hashPin(pin);
    return state.cashiers.any(
      (c) => c.id != excludeCashierId && c.pinHash == hash,
    );
  }

  /// Adds a new cashier profile to SQLite (`StaffMembers`) and state.
  Future<StaffCashier> addCashier({
    required String name,
    required String pin,
  }) async {
    _hasUserModified = true;
    final cashier = StaffCashier(
      id: const Uuid().v4(),
      name: name.trim(),
      pinHash: OwnerPinNotifier.hashPin(pin),
      isActive: true,
      createdAt: DateTime.now(),
    );
    final updatedList = [...state.cashiers, cashier];
    final nextActive =
        state.activeCashier != null ? state.activeCashierId : cashier.id;
    final next = StaffCashiersState(
      cashiers: updatedList,
      activeCashierId: nextActive,
    );
    state = next;

    final dao = _tryReadDao();
    if (dao != null) {
      try {
        await dao.upsertStaff(cashier.toCompanion(isSynced: false));
        _invalidateSync();
      } catch (_) {}
    }
    await _persistPrefs(next);
    return cashier;
  }

  Future<void> updateCashier({
    required String id,
    String? name,
    String? newPin,
    bool? isActive,
  }) async {
    _hasUserModified = true;
    StaffCashier? updatedItem;
    final updatedList = state.cashiers.map((c) {
      if (c.id != id) return c;
      updatedItem = c.copyWith(
        name: name?.trim(),
        pinHash: newPin != null ? OwnerPinNotifier.hashPin(newPin) : null,
        isActive: isActive,
      );
      return updatedItem!;
    }).toList();

    var nextActiveId = state.activeCashierId;
    if (isActive == false && nextActiveId == id) {
      nextActiveId = null;
    }

    final next = StaffCashiersState(
      cashiers: updatedList,
      activeCashierId: nextActiveId,
    );
    state = next;

    final dao = _tryReadDao();
    if (dao != null && updatedItem != null) {
      try {
        await dao.upsertStaff(
          updatedItem!.toCompanion(isSynced: false),
        );
        _invalidateSync();
      } catch (_) {}
    }
    await _persistPrefs(next);
  }

  Future<void> deleteCashier(String id) async {
    _hasUserModified = true;
    final updatedList = state.cashiers.where((c) => c.id != id).toList();
    final nextActiveId =
        state.activeCashierId == id ? null : state.activeCashierId;
    final next = StaffCashiersState(
      cashiers: updatedList,
      activeCashierId: nextActiveId,
    );
    state = next;

    final dao = _tryReadDao();
    if (dao != null) {
      try {
        await dao.deleteStaff(id);
        _invalidateSync();
      } catch (_) {}
    }
    await _persistPrefs(next);
  }

  bool verifyPinForCashier(String cashierId, String pin) {
    final hash = OwnerPinNotifier.hashPin(pin);
    for (final c in state.cashiers) {
      if (c.id == cashierId && c.isActive) {
        return c.pinHash == hash;
      }
    }
    return false;
  }

  /// Verifies [pin] for [cashierId] and switches the active counter cashier on match.
  Future<bool> verifyAndSelectCashier(String cashierId, String pin) async {
    if (!verifyPinForCashier(cashierId, pin)) return false;
    await selectCashierDirect(cashierId);
    return true;
  }

  /// Directly sets the active cashier (used by Owner when handing over a shift).
  Future<void> selectCashierDirect(String? cashierId) async {
    _hasUserModified = true;
    final validId = (cashierId != null &&
            state.cashiers.any((c) => c.id == cashierId && c.isActive))
        ? cashierId
        : null;
    final next = StaffCashiersState(
      cashiers: state.cashiers,
      activeCashierId: validId,
    );
    state = next;
    await _persistPrefs(next);
  }

  Future<void> clearAll() async {
    _hasUserModified = true;
    state = const StaffCashiersState();
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_kCashiersJson);
      await prefs.remove(_kActiveCashierId);
    } catch (_) {}
  }
}

final staffCashiersProvider =
    StateNotifierProvider<StaffCashiersNotifier, StaffCashiersState>((ref) {
  return StaffCashiersNotifier(ref);
});

/// Legacy fallback cache for `saleId -> operatorName` attribution.
/// New sales store `cashierId` & `cashierName` directly in the SQLite `Sales`
/// table (and sync to Supabase `sales`), while this map preserves attribution
/// for any sales created before schema v2.
class SaleCashierLogNotifier extends StateNotifier<Map<String, String>> {
  static const _kSaleCashierMap = 'sale_cashier_log_v1';
  static const _maxEntries = 5000;

  bool _hasUserModified = false;

  SaleCashierLogNotifier() : super(const {}) {
    load();
  }

  Future<void> load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      if (_hasUserModified) return;
      final raw = prefs.getString(_kSaleCashierMap);
      if (raw == null || raw.isEmpty) return;
      final decoded = jsonDecode(raw);
      if (decoded is! Map) return;
      state = {
        for (final entry in decoded.entries)
          if (entry.key is String && entry.value is String)
            entry.key as String: entry.value as String,
      };
    } catch (_) {}
  }

  Future<void> recordSaleCashier(String saleId, String cashierName) async {
    final trimmed = cashierName.trim();
    if (saleId.isEmpty || trimmed.isEmpty) return;
    _hasUserModified = true;

    final next = Map<String, String>.from(state);
    next[saleId] = trimmed;

    if (next.length > _maxEntries) {
      final excess = next.length - _maxEntries;
      final keysToRemove = next.keys.take(excess).toList();
      for (final k in keysToRemove) {
        next.remove(k);
      }
    }

    state = Map.unmodifiable(next);
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_kSaleCashierMap, jsonEncode(next));
    } catch (_) {}
  }

  Future<void> clearAll() async {
    _hasUserModified = true;
    state = const {};
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_kSaleCashierMap);
    } catch (_) {}
  }
}

final saleCashierLogProvider =
    StateNotifierProvider<SaleCashierLogNotifier, Map<String, String>>((ref) {
  return SaleCashierLogNotifier();
});

/// Returns the display name of whoever is currently operating the POS counter:
/// - In Cashier Mode: the active named Cashier (e.g. `"Kasun"`), or `"Cashier"`
/// - In Owner Mode (or when Cashier Mode is off): `"Owner"`
final activeOperatorNameProvider = Provider<String>((ref) {
  final pinState = ref.watch(ownerPinProvider);
  final staffState = ref.watch(staffCashiersProvider);
  if (pinState.isCashierRestricted) {
    return staffState.activeCashier?.name ?? 'Cashier';
  }
  return 'Owner';
});
