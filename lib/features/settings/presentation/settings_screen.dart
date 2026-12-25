import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/l10n/app_language_provider.dart';
import '../../../core/network/connectivity_provider.dart';
import '../../../core/services/sync_service.dart';
import '../../../core/theme/app_theme.dart';
import '../../../shared/widgets/owner_lock_gate.dart';
import '../../auth/providers/auth_provider.dart';
import '../providers/owner_pin_provider.dart';
import '../providers/shop_settings_provider.dart';
import '../providers/staff_cashiers_provider.dart';
import 'cloud_backup_settings_screen.dart';
import 'general_printer_settings_screen.dart';
import 'security_settings_screen.dart';
import 'shop_profile_settings_screen.dart';
import 'staff_management_screen.dart';

class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  Future<void> _confirmSignOut(BuildContext context, WidgetRef ref) async {
    final s = ref.read(appStringsProvider);
    final pendingCount = ref.read(syncStatusProvider).value?.pendingCount ?? 0;
    final warningLine = pendingCount > 0
        ? s.t(
            'You currently have $pendingCount items not yet backed up to Cloud.\n\n',
            'දැනට Cloud Backup නොකළ items $pendingCountක් තියෙනවා.\n\n',
          )
        : '';
    final confirm = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: Text(
          s.t('Sign Out?', 'ඉවත් වෙන්නද (Sign Out)?'),
          style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
        ),
        content: Text(
          '$warningLine'
          '${s.t(
            'Signing back in with this same account will keep all local data on this device.\nHowever, signing in with a different shop account will clear previous local data.',
            'ඔබ නැවත මේ account එකෙන්ම sign in වුණොත් phone එකේ තියෙන local data නැති වෙන්නේ නෑ.\nහැබැයි වෙනත් කඩේක email එකකින් log වුණොත් පරණ local data clear කරනවා.',
          )}',
          style: const TextStyle(fontSize: 13.5, color: AppTheme.textSecondary),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(s.cancel),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: AppTheme.dangerFg,
            ),
            onPressed: () => Navigator.pop(context, true),
            child: Text(s.signOut),
          ),
        ],
      ),
    );

    if (confirm == true) {
      try {
        await ref.read(authServiceProvider).signOut();
        if (context.mounted) {
          Navigator.of(context).popUntil((route) => route.isFirst);
        }
      } catch (e) {
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              backgroundColor: AppTheme.dangerFg,
              content: Text('${s.t('Sign out failed', 'Sign out අසාර්ථකයි')}: $e'),
            ),
          );
        }
      }
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(appStringsProvider);
    final language = ref.watch(appLanguageProvider);
    final authUser = ref.watch(currentAuthUserProvider);
    final settings = ref.watch(shopSettingsProvider);
    final pinState = ref.watch(ownerPinProvider);
    final staffState = ref.watch(staffCashiersProvider);
    final activeCashierCount = staffState.activeCashiers.length;
    final isOnline = ref.watch(isOnlineProvider);
    final syncStatus = ref.watch(syncStatusProvider).asData?.value;
    final logoBytes = settings.logoBytes;

    final pendingCount = syncStatus?.pendingCount ?? 0;
    final backupBadgeLabel = !isOnline
        ? s.offline
        : pendingCount > 0
            ? s.t('$pendingCount pending', '$pendingCountක් ඉතිරියි')
            : s.t('Synced', 'Sync වෙලා');
    final backupBadgeBg = !isOnline
        ? AppTheme.dangerBg
        : pendingCount > 0
            ? AppTheme.warningBg
            : AppTheme.primaryLight;
    final backupBadgeFg = !isOnline
        ? AppTheme.dangerFg
        : pendingCount > 0
            ? AppTheme.warningFg
            : AppTheme.primaryDark;

    return OwnerLockGate(
      screenTitle: s.settingsTitle,
      lockedDescription: s.t(
        'Shop settings, security PIN, cloud backup, and account options are restricted to the Owner.',
        'කඩේ සැකසුම්, Security PIN, Cloud Backup සහ ගිණුම් විස්තර අයිතිකරුට පමණක් සීමා වේ.',
      ),
      child: Scaffold(
        appBar: AppBar(
          title: Text(s.settingsTitle),
          actions: const [
            OwnerLockActionButton(),
          ],
        ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
        children: [
          // Top Shop & Account Profile Header Card
          Card(
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => const ShopProfileSettingsScreen(),
                  ),
                );
              },
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Row(
                  children: [
                    Container(
                      width: 56,
                      height: 56,
                      clipBehavior: Clip.antiAlias,
                      decoration: BoxDecoration(
                        color: AppTheme.primaryLight,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: AppTheme.borderSubtle),
                      ),
                      child: logoBytes != null
                          ? Image.memory(logoBytes, fit: BoxFit.contain)
                          : const Icon(
                              Icons.storefront_rounded,
                              size: 28,
                              color: AppTheme.primaryGreen,
                            ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            settings.shopName.trim().isEmpty
                                ? 'My Grocery Shop'
                                : settings.shopName,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 16.5,
                              fontWeight: FontWeight.w800,
                              color: AppTheme.textPrimary,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            authUser != null && authUser.email.isNotEmpty
                                ? authUser.email
                                : s.t(
                                    'Tap to edit shop details & logo',
                                    'කඩේ විස්තර සහ Logo වෙනස් කිරීමට tap කරන්න',
                                  ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 12.5,
                              color: AppTheme.textSecondary,
                            ),
                          ),
                          if (settings.shopPhone.trim().isNotEmpty) ...[
                            const SizedBox(height: 2),
                            Text(
                              settings.shopPhone,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: AppTheme.primaryGreen,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    const Icon(
                      Icons.chevron_right_rounded,
                      color: AppTheme.textSecondary,
                    ),
                  ],
                ),
              ),
            ),
          ),

          const SizedBox(height: 18),
          _GroupLabel(s.t('SHOP & GENERAL', 'කඩේ සහ සාමාන්‍ය')),
          const SizedBox(height: 8),

          Card(
            clipBehavior: Clip.antiAlias,
            child: Column(
              children: [
                _SettingsMenuTile(
                  icon: Icons.storefront_rounded,
                  iconBg: AppTheme.primaryLight,
                  iconColor: AppTheme.primaryGreen,
                  title: s.shopProfileTitle,
                  subtitle: s.t(
                    'Shop name, address, phone, logo & receipt footer',
                    'කඩේ නම, ලිපිනය, Phone, Logo සහ බිල් Footer',
                  ),
                  onTap: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => const ShopProfileSettingsScreen(),
                      ),
                    );
                  },
                ),
                const Divider(height: 1, indent: 68),
                _SettingsMenuTile(
                  icon: Icons.tune_rounded,
                  iconBg: AppTheme.infoBg,
                  iconColor: AppTheme.infoFg,
                  title: s.generalPrinterTitle,
                  subtitle:
                      '${language.displayName} • ${settings.paperWidthMm}mm • ${s.t('Auto-Print', 'Auto-Print')} ${settings.autoPrintReceipt ? 'ON' : 'OFF'}',
                  badgeLabel: language.shortLabel,
                  badgeBg: AppTheme.infoBg,
                  badgeFg: AppTheme.infoFg,
                  onTap: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => const GeneralPrinterSettingsScreen(),
                      ),
                    );
                  },
                ),
              ],
            ),
          ),

          const SizedBox(height: 18),
          _GroupLabel(s.t('SECURITY & PRIVACY', 'ආරක්ෂාව සහ දත්ත')),
          const SizedBox(height: 8),

          Card(
            clipBehavior: Clip.antiAlias,
            child: Column(
              children: [
                _SettingsMenuTile(
                  icon: Icons.lock_clock_rounded,
                  iconBg: pinState.isEnabled
                      ? AppTheme.primaryLight
                      : AppTheme.surfaceBg,
                  iconColor: pinState.isEnabled
                      ? AppTheme.primaryGreen
                      : AppTheme.textSecondary,
                  title: s.securityPrivacyTitle,
                  subtitle: s.t(
                    'Cashier Mode, Owner PIN lock, auto-lock & data privacy',
                    'Cashier Mode, Owner PIN Lock, Auto-Lock සහ දත්ත ආරක්ෂාව',
                  ),
                  badgeLabel: pinState.isEnabled
                      ? (pinState.cashierModeEnabled ? 'Cashier ON' : 'PIN ON')
                      : 'PIN OFF',
                  badgeBg: pinState.isEnabled
                      ? (pinState.cashierModeEnabled
                          ? AppTheme.warningBg
                          : AppTheme.primaryLight)
                      : AppTheme.surfaceBg,
                  badgeFg: pinState.isEnabled
                      ? (pinState.cashierModeEnabled
                          ? AppTheme.warningFg
                          : AppTheme.primaryDark)
                      : AppTheme.textSecondary,
                  onTap: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => const SecuritySettingsScreen(),
                      ),
                    );
                  },
                ),
                const Divider(height: 1, indent: 68),
                _SettingsMenuTile(
                  icon: Icons.groups_2_rounded,
                  iconBg: activeCashierCount > 0
                      ? AppTheme.primaryLight
                      : AppTheme.surfaceBg,
                  iconColor: activeCashierCount > 0
                      ? AppTheme.primaryGreen
                      : AppTheme.textSecondary,
                  title: s.t('Staff & Cashiers', 'සේවකයින් (Cashiers)'),
                  subtitle: s.t(
                    'Add cashiers with individual 4-digit PINs & track sales per cashier',
                    'වෙන වෙනම 4-digit PIN සහිත Cashiers ලා එකතු කර බිල් පාලනය කරන්න',
                  ),
                  badgeLabel: activeCashierCount > 0
                      ? s.t(
                          '$activeCashierCount Active',
                          '$activeCashierCount සක්‍රීයයි',
                        )
                      : s.t('Add Staff', 'එකතු කරන්න'),
                  badgeBg: activeCashierCount > 0
                      ? AppTheme.primaryLight
                      : AppTheme.surfaceBg,
                  badgeFg: activeCashierCount > 0
                      ? AppTheme.primaryDark
                      : AppTheme.textSecondary,
                  onTap: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => const StaffManagementScreen(),
                      ),
                    );
                  },
                ),
                const Divider(height: 1, indent: 68),
                _SettingsMenuTile(
                  icon: Icons.cloud_sync_rounded,
                  iconBg: backupBadgeBg,
                  iconColor: backupBadgeFg,
                  title: s.cloudBackupTitle,
                  subtitle: s.t(
                    'Cloud backup, phone restore & sync status',
                    'Cloud Backup, Phone Restore සහ Sync තත්වය',
                  ),
                  badgeLabel: backupBadgeLabel,
                  badgeBg: backupBadgeBg,
                  badgeFg: backupBadgeFg,
                  onTap: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => const CloudBackupSettingsScreen(),
                      ),
                    );
                  },
                ),
              ],
            ),
          ),

          if (authUser != null) ...[
            const SizedBox(height: 18),
            _GroupLabel(s.t('ACCOUNT', 'ගිණුම')),
            const SizedBox(height: 8),
            Card(
              clipBehavior: Clip.antiAlias,
              child: ListTile(
                contentPadding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
                leading: Container(
                  width: 42,
                  height: 42,
                  decoration: BoxDecoration(
                    color: AppTheme.dangerBg,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Icon(
                    Icons.logout_rounded,
                    color: AppTheme.dangerFg,
                    size: 20,
                  ),
                ),
                title: Text(
                  s.signOut,
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: AppTheme.dangerFg,
                  ),
                ),
                subtitle: Text(
                  authUser.email.isNotEmpty
                      ? s.t(
                          'Signed in as ${authUser.email}',
                          '${authUser.email} ලෙස sign in වී ඇත',
                        )
                      : s.t(
                          'Sign out of this shop account',
                          'මේ කඩේ ගිණුමෙන් ඉවත් වන්න',
                        ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 12,
                    color: AppTheme.textSecondary,
                  ),
                ),
                onTap: () => _confirmSignOut(context, ref),
              ),
            ),
          ],

          const SizedBox(height: 24),
          const Center(
            child: Text(
              'Grocery POS • Offline-First Edition v1.0.0',
              style: TextStyle(
                fontSize: 12,
                color: AppTheme.textSecondary,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
        ],
      ),
      ),
    );
  }
}

class _GroupLabel extends StatelessWidget {
  final String text;

  const _GroupLabel(this.text);

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(left: 4),
      child: Text(
        text,
        style: const TextStyle(
          fontSize: 11.5,
          fontWeight: FontWeight.w800,
          letterSpacing: 0.7,
          color: AppTheme.textSecondary,
        ),
      ),
    );
  }
}

class _SettingsMenuTile extends StatelessWidget {
  final IconData icon;
  final Color iconBg;
  final Color iconColor;
  final String title;
  final String subtitle;
  final String? badgeLabel;
  final Color? badgeBg;
  final Color? badgeFg;
  final VoidCallback onTap;

  const _SettingsMenuTile({
    required this.icon,
    required this.iconBg,
    required this.iconColor,
    required this.title,
    required this.subtitle,
    this.badgeLabel,
    this.badgeBg,
    this.badgeFg,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      leading: Container(
        width: 42,
        height: 42,
        decoration: BoxDecoration(
          color: iconBg,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Icon(icon, color: iconColor, size: 22),
      ),
      title: Row(
        children: [
          Expanded(
            child: Text(
              title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w700,
                color: AppTheme.textPrimary,
              ),
            ),
          ),
          if (badgeLabel != null) ...[
            const SizedBox(width: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: BoxDecoration(
                color: badgeBg ?? AppTheme.surfaceBg,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Text(
                badgeLabel!,
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  color: badgeFg ?? AppTheme.textSecondary,
                ),
              ),
            ),
          ],
        ],
      ),
      subtitle: Padding(
        padding: const EdgeInsets.only(top: 2),
        child: Text(
          subtitle,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(
            fontSize: 12,
            color: AppTheme.textSecondary,
          ),
        ),
      ),
      trailing: const Icon(
        Icons.chevron_right_rounded,
        color: AppTheme.textSecondary,
      ),
      onTap: onTap,
    );
  }
}
