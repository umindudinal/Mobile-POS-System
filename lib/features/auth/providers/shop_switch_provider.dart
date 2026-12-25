import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/legacy.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../../core/services/sync_service.dart';
import '../../billing/providers/cart_provider.dart';
import '../../billing/providers/held_bills_provider.dart';
import '../../reports/providers/reports_provider.dart';
import '../../settings/providers/owner_pin_provider.dart';
import '../../settings/providers/shop_settings_provider.dart';
import '../../settings/providers/staff_cashiers_provider.dart';
import 'auth_provider.dart';

enum ShopSwitchStatus {
  idle,
  checking,
  needsConfirmation,
  switching,
  verified,
}

class ShopSwitchState {
  final ShopSwitchStatus status;
  final String? activeUserId;
  final String? previousUserId;
  final String? previousEmail;
  final String? newEmail;
  final int localRecordCount;
  final int pendingUnsyncedCount;
  final String? errorMessage;
  final String? infoMessage;

  const ShopSwitchState({
    this.status = ShopSwitchStatus.idle,
    this.activeUserId,
    this.previousUserId,
    this.previousEmail,
    this.newEmail,
    this.localRecordCount = 0,
    this.pendingUnsyncedCount = 0,
    this.errorMessage,
    this.infoMessage,
  });

  bool isVerifiedFor(String userId) =>
      status == ShopSwitchStatus.verified && activeUserId == userId;

  ShopSwitchState copyWith({
    ShopSwitchStatus? status,
    String? activeUserId,
    String? previousUserId,
    String? previousEmail,
    String? newEmail,
    int? localRecordCount,
    int? pendingUnsyncedCount,
    String? errorMessage,
    bool clearError = false,
    String? infoMessage,
    bool clearInfo = false,
  }) {
    return ShopSwitchState(
      status: status ?? this.status,
      activeUserId: activeUserId ?? this.activeUserId,
      previousUserId: previousUserId ?? this.previousUserId,
      previousEmail: previousEmail ?? this.previousEmail,
      newEmail: newEmail ?? this.newEmail,
      localRecordCount: localRecordCount ?? this.localRecordCount,
      pendingUnsyncedCount: pendingUnsyncedCount ?? this.pendingUnsyncedCount,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
      infoMessage: clearInfo ? null : (infoMessage ?? this.infoMessage),
    );
  }
}

/// Ensures local SQLite data & shop settings are preserved when the SAME shop
/// signs out and signs back in, and safely cleared + cloud-restored only when
/// a DIFFERENT shop account signs in on the same device.
class ShopSwitchNotifier extends StateNotifier<ShopSwitchState> {
  static const kLastUserId = 'last_signed_in_user_id';
  static const kLastUserEmail = 'last_signed_in_email';
  static const kPendingSignupShopName = 'pending_signup_shop_name';

  final Ref _ref;
  String? _inFlightUserId;

  ShopSwitchNotifier(this._ref) : super(const ShopSwitchState());

  static Future<void> savePendingSignupShopName(String shopName) async {
    final trimmed = shopName.trim();
    if (trimmed.isEmpty) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(kPendingSignupShopName, trimmed);
    } catch (_) {}
  }

  void resetOnSignOut() {
    _inFlightUserId = null;
    // IMPORTANT: Keep kLastUserId & kLastUserEmail in SharedPreferences so
    // signing back into the SAME shop preserves all local data.
    state = const ShopSwitchState(status: ShopSwitchStatus.idle);
  }

  void clearInfoMessage() {
    if (state.infoMessage != null) {
      state = state.copyWith(clearInfo: true);
    }
  }

  Future<void> checkAccount(AuthUserInfo user) async {
    if (state.isVerifiedFor(user.id)) return;
    if (_inFlightUserId == user.id) return;
    _inFlightUserId = user.id;

    state = ShopSwitchState(
      status: ShopSwitchStatus.checking,
      activeUserId: user.id,
      newEmail: user.email,
    );

    try {
      final prefs = await SharedPreferences.getInstance();
      final lastUserId = prefs.getString(kLastUserId);
      final lastEmail = prefs.getString(kLastUserEmail);

      // First login on this device (or upgrade from older version) or
      // SAME shop signing back in -> preserve ALL local data & settings!
      if (lastUserId == null || lastUserId.isEmpty || lastUserId == user.id) {
        final pendingName = prefs.getString(kPendingSignupShopName);
        await prefs.setString(kLastUserId, user.id);
        await prefs.setString(kLastUserEmail, user.email);
        if (pendingName != null && pendingName.trim().isNotEmpty) {
          await prefs.remove(kPendingSignupShopName);
          final currentSettings = _ref.read(shopSettingsProvider);
          await _ref
              .read(shopSettingsProvider.notifier)
              .save(currentSettings.copyWith(shopName: pendingName.trim()));
        }

        if (!mounted) return;
        _inFlightUserId = null;
        state = ShopSwitchState(
          status: ShopSwitchStatus.verified,
          activeUserId: user.id,
          newEmail: user.email,
        );
        return;
      }

      // DIFFERENT shop account detected on the same device!
      final syncService = _ref.read(syncServiceProvider);
      final localCount = await syncService.getTotalLocalRecordCount();
      final syncStatus = await syncService.getStatus();

      if (!mounted) return;

      // If previous shop had zero local rows, switch automatically without
      // interrupting the user with a data-loss warning.
      if (localCount == 0) {
        _inFlightUserId = null;
        await confirmSwitchAndClear(user, silentAutoSwitch: true);
        return;
      }

      _inFlightUserId = null;
      state = ShopSwitchState(
        status: ShopSwitchStatus.needsConfirmation,
        activeUserId: user.id,
        previousUserId: lastUserId,
        previousEmail: lastEmail,
        newEmail: user.email,
        localRecordCount: localCount,
        pendingUnsyncedCount: syncStatus.pendingCount,
      );
    } catch (e) {
      if (!mounted) return;
      _inFlightUserId = null;
      state = state.copyWith(
        status: ShopSwitchStatus.needsConfirmation,
        activeUserId: user.id,
        newEmail: user.email,
        errorMessage: 'Data පරීක්ෂා කිරීමේදී දෝෂයක් ඇතිවුණා: $e',
      );
    }
  }

  /// Clears previous shop's local SQLite data, cart, settings, logo, and PIN,
  /// attempts to restore the new shop's Cloud backup, and remembers [user.id].
  Future<void> confirmSwitchAndClear(
    AuthUserInfo user, {
    bool silentAutoSwitch = false,
  }) async {
    state = state.copyWith(
      status: ShopSwitchStatus.switching,
      activeUserId: user.id,
      newEmail: user.email,
      clearError: true,
    );

    try {
      final syncService = _ref.read(syncServiceProvider);
      final prefs = await SharedPreferences.getInstance();
      final pendingName = prefs.getString(kPendingSignupShopName);
      if (pendingName != null) {
        await prefs.remove(kPendingSignupShopName);
      }

      // 1. Wipe old shop's local SQLite database & backup timestamps
      await syncService.clearAllLocalData();

      // 2. Clear any open cart & held bills from the previous shop
      _ref.read(cartProvider.notifier).clearCart();
      _ref.read(heldBillsProvider.notifier).clearAll();

      // 3. Remove previous shop's PIN lock & staff profiles so the new shop is never locked out
      await _ref.read(ownerPinProvider.notifier).disablePin();
      await _ref.read(staffCashiersProvider.notifier).clearAll();
      await _ref.read(saleCashierLogProvider.notifier).clearAll();

      // 4. Reset previous shop's profile, logo, and printer preferences
      await _ref
          .read(shopSettingsProvider.notifier)
          .resetToDefaults(shopName: pendingName);

      // 5. Try to auto-restore the new shop's cloud backup (safe if offline)
      String message;
      try {
        final summary = await syncService.restoreFromCloud(replaceLocal: true);
        await _ref.read(staffCashiersProvider.notifier).reloadFromDatabase();
        if (summary.totalCount > 0) {
          message =
              'අලුත් කඩේට මාරු වුණා! Cloud backup එකෙන් ${summary.shortSummary} restore කළා.';
        } else if (silentAutoSwitch) {
          message = 'අලුත් කඩේ account එකට සාදරයෙන් පිළිගනිමු!';
        } else {
          message =
              'කලින් කඩේ local data clear කරලා අලුත් කඩේට සාර්ථකව මාරු වුණා!';
        }
      } catch (_) {
        message =
            'කලින් කඩේ local data clear කළා. Internet ආවම Settings වලින් Cloud Restore කරගන්න.';
      }

      // 6. Remember the new shop account as the owner of this local database
      await prefs.setString(kLastUserId, user.id);
      await prefs.setString(kLastUserEmail, user.email);

      // 7. Refresh derived providers
      _ref.invalidate(dailyReportProvider);
      _ref.invalidate(syncStatusProvider);

      if (!mounted) return;
      state = ShopSwitchState(
        status: ShopSwitchStatus.verified,
        activeUserId: user.id,
        newEmail: user.email,
        infoMessage: message,
      );
    } catch (e) {
      if (!mounted) return;
      state = state.copyWith(
        status: ShopSwitchStatus.needsConfirmation,
        errorMessage: 'Account මාරු කිරීමට නොහැකි වුණා: $e',
      );
    }
  }
}

final shopSwitchProvider =
    StateNotifierProvider<ShopSwitchNotifier, ShopSwitchState>((ref) {
  return ShopSwitchNotifier(ref);
});
