import 'package:flutter_riverpod/legacy.dart';
import 'package:shared_preferences/shared_preferences.dart';

class OwnerPinState {
  final bool isEnabled;
  final String? pinHash;
  final bool isUnlocked;
  final int autoLockSeconds; // 0 = immediate, 30 (default), 60, 300
  final bool cashierModeEnabled;
  final bool isOwnerSessionActive;
  final bool hasSelectedRole;

  const OwnerPinState({
    this.isEnabled = false,
    this.pinHash,
    this.isUnlocked = false,
    this.autoLockSeconds = 30,
    this.cashierModeEnabled = false,
    this.isOwnerSessionActive = false,
    this.hasSelectedRole = false,
  });

  /// True when Whole-App POS PIN lock is enabled (Cashier Mode OFF) and locked.
  bool get isLocked => isEnabled && !cashierModeEnabled && !isUnlocked;

  /// True when Cashier Mode is enabled and the user must pick Owner or Cashier
  /// (+ enter PIN) right after login / app start / shift switch.
  bool get needsRoleSelection =>
      isEnabled && cashierModeEnabled && !hasSelectedRole;

  /// True when Cashier Mode is active and Owner Mode has not been unlocked.
  /// Cashiers can bill & view stock/prices, while Cost Price, Profit, Reports,
  /// Product Editing, and Settings remain locked behind the Owner PIN.
  bool get isCashierRestricted =>
      isEnabled && cashierModeEnabled && !isOwnerSessionActive;

  /// True when Cashier Mode is enabled, and the Owner has unlocked full access
  /// for the current session.
  bool get isOwnerUnlockedInCashierMode =>
      isEnabled && cashierModeEnabled && isOwnerSessionActive;

  OwnerPinState copyWith({
    bool? isEnabled,
    String? pinHash,
    bool clearHash = false,
    bool? isUnlocked,
    int? autoLockSeconds,
    bool? cashierModeEnabled,
    bool? isOwnerSessionActive,
    bool? hasSelectedRole,
  }) {
    return OwnerPinState(
      isEnabled: isEnabled ?? this.isEnabled,
      pinHash: clearHash ? null : (pinHash ?? this.pinHash),
      isUnlocked: isUnlocked ?? this.isUnlocked,
      autoLockSeconds: autoLockSeconds ?? this.autoLockSeconds,
      cashierModeEnabled: cashierModeEnabled ?? this.cashierModeEnabled,
      isOwnerSessionActive: isOwnerSessionActive ?? this.isOwnerSessionActive,
      hasSelectedRole: hasSelectedRole ?? this.hasSelectedRole,
    );
  }
}

class OwnerPinNotifier extends StateNotifier<OwnerPinState> {
  static const _kPinEnabled = 'owner_pin_enabled';
  static const _kPinHash = 'owner_pin_hash_v1';
  static const _kAutoLockSeconds = 'owner_pin_auto_lock_seconds';
  static const _kCashierMode = 'owner_cashier_mode';
  static const _kSalt = 'grocery_pos_lk_owner_pin_salt_2026';

  bool _hasUserModified = false;

  OwnerPinNotifier() : super(const OwnerPinState()) {
    load();
  }

  /// Pure-Dart salted iterative hash so the 4-digit PIN is never stored in plaintext.
  static String hashPin(String pin) {
    var acc1 = 0x811c9dc5;
    var acc2 = 0x9e3779b9;
    final input = '$_kSalt:$pin';
    for (var round = 0; round < 512; round++) {
      for (var i = 0; i < input.length; i++) {
        final code = input.codeUnitAt(i) ^ (round & 0xff);
        acc1 = ((acc1 ^ code) * 0x01000193) & 0xffffffff;
        acc2 = (((acc2 << 5) | (acc2 >>> 27)) ^ code ^ acc1) & 0xffffffff;
      }
    }
    return '${acc1.toRadixString(16).padLeft(8, '0')}'
        '${acc2.toRadixString(16).padLeft(8, '0')}';
  }

  Future<void> load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      if (_hasUserModified) return;
      final enabled = prefs.getBool(_kPinEnabled) ?? false;
      final hash = prefs.getString(_kPinHash);
      final timeout = prefs.getInt(_kAutoLockSeconds) ?? 30;
      final cashierMode = prefs.getBool(_kCashierMode) ?? false;
      if (enabled && hash != null && hash.isNotEmpty) {
        state = OwnerPinState(
          isEnabled: true,
          pinHash: hash,
          isUnlocked: false,
          autoLockSeconds: timeout,
          cashierModeEnabled: cashierMode,
          isOwnerSessionActive: false,
          hasSelectedRole: false,
        );
      } else {
        state = OwnerPinState(
          isEnabled: false,
          isUnlocked: false,
          autoLockSeconds: timeout,
          cashierModeEnabled: false,
          isOwnerSessionActive: false,
          hasSelectedRole: false,
        );
      }
    } catch (_) {}
  }

  bool verifyPin(String pin) {
    if (!state.isEnabled || state.pinHash == null) return true;
    return hashPin(pin) == state.pinHash;
  }

  bool unlockWithPin(String pin) {
    if (verifyPin(pin)) {
      state = state.copyWith(
        isUnlocked: true,
        isOwnerSessionActive: true,
        hasSelectedRole: true,
      );
      return true;
    }
    return false;
  }

  /// Completes post-login Role Selection as a Cashier (enters POS in Cashier Mode).
  void enterCashierSession() {
    if (!state.isEnabled) return;
    state = state.copyWith(
      isUnlocked: false,
      isOwnerSessionActive: false,
      hasSelectedRole: true,
    );
  }

  /// Drops from Owner Mode back to Cashier Mode (or locks whole POS if Cashier Mode is off).
  void lock() {
    if (!state.isEnabled) return;
    state = state.copyWith(
      isUnlocked: false,
      isOwnerSessionActive: false,
      hasSelectedRole: state.cashierModeEnabled,
    );
  }

  /// Returns to the post-login Owner vs Cashier Role Selection screen.
  void requireRoleSelection() {
    if (!state.isEnabled) return;
    state = state.copyWith(
      isUnlocked: false,
      isOwnerSessionActive: false,
      hasSelectedRole: false,
    );
  }

  /// Returns true and locks the POS (or returns to Cashier Mode) if
  /// [backgroundedAt] was at least [OwnerPinState.autoLockSeconds] ago.
  bool lockIfTimedOut(DateTime backgroundedAt, {DateTime? now}) {
    if (!state.isEnabled) return false;
    final hasActiveUnlock = state.cashierModeEnabled
        ? state.isOwnerSessionActive
        : state.isUnlocked;
    if (!hasActiveUnlock) return false;
    final elapsed = (now ?? DateTime.now()).difference(backgroundedAt);
    if (elapsed.inSeconds >= state.autoLockSeconds) {
      lock();
      return true;
    }
    return false;
  }

  Future<void> setPin(String newPin) async {
    _hasUserModified = true;
    final hashed = hashPin(newPin);
    state = state.copyWith(
      isEnabled: true,
      pinHash: hashed,
      isUnlocked: true,
      isOwnerSessionActive: true,
      hasSelectedRole: true,
    );
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_kPinEnabled, true);
      await prefs.setString(_kPinHash, hashed);
    } catch (_) {}
  }

  Future<void> setCashierMode(bool enabled) async {
    if (enabled && !state.isEnabled) return;
    _hasUserModified = true;
    state = state.copyWith(
      cashierModeEnabled: enabled,
      isOwnerSessionActive: enabled ? true : false,
      hasSelectedRole: true,
    );
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_kCashierMode, enabled);
    } catch (_) {}
  }

  Future<void> setAutoLockSeconds(int seconds) async {
    _hasUserModified = true;
    state = state.copyWith(autoLockSeconds: seconds);
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setInt(_kAutoLockSeconds, seconds);
    } catch (_) {}
  }

  Future<void> disablePin() async {
    _hasUserModified = true;
    state = state.copyWith(
      isEnabled: false,
      clearHash: true,
      isUnlocked: false,
      cashierModeEnabled: false,
      isOwnerSessionActive: false,
      hasSelectedRole: false,
    );
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_kPinEnabled, false);
      await prefs.remove(_kPinHash);
      await prefs.remove(_kCashierMode);
    } catch (_) {}
  }
}

final ownerPinProvider =
    StateNotifierProvider<OwnerPinNotifier, OwnerPinState>((ref) {
  return OwnerPinNotifier();
});
