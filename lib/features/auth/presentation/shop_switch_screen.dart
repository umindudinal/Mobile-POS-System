import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/l10n/app_language_provider.dart';
import '../../../core/theme/app_theme.dart';
import '../providers/auth_provider.dart';
import '../providers/shop_switch_provider.dart';

/// Shown when a signed-in user is being verified against the local database
/// owner, or when a DIFFERENT shop account signs in on the same device.
class ShopSwitchScreen extends ConsumerWidget {
  final AuthUserInfo user;

  const ShopSwitchScreen({
    super.key,
    required this.user,
  });

  Future<void> _onConfirmSwitch(
    BuildContext context,
    WidgetRef ref,
    ShopSwitchState state,
  ) async {
    if (state.pendingUnsyncedCount > 0) {
      final s = ref.read(appStringsProvider);
      final confirm = await showDialog<bool>(
        context: context,
        builder: (_) => AlertDialog(
          title: Text(
            s.t('Final Confirmation', 'අවසාන තහවුරු කිරීම'),
            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
          ),
          content: Text(
            s.t(
              '${state.pendingUnsyncedCount} unsynced items will be permanently cleared. '
                  'Are you sure you want to clear the previous shop local data and switch?',
              'Cloud Backup නොකළ items ${state.pendingUnsyncedCount}ක් ස්ථිරවම clear වෙනවා. '
                  'ඇත්තටම කලින් කඩේ local data මකලා අලුත් කඩේට මාරු වෙන්නද?',
            ),
            style:
                const TextStyle(fontSize: 13.5, color: AppTheme.textSecondary),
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
              child: Text(s.t('Clear & Switch', 'Clear කර මාරු වන්න')),
            ),
          ],
        ),
      );
      if (confirm != true) return;
    }

    await ref.read(shopSwitchProvider.notifier).confirmSwitchAndClear(user);
  }

  Future<void> _onCancelAndSignOut(BuildContext context, WidgetRef ref) async {
    try {
      await ref.read(authServiceProvider).signOut();
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: AppTheme.dangerFg,
            content: Text('Sign out failed: $e'),
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(appStringsProvider);
    final state = ref.watch(shopSwitchProvider);

    if (state.status == ShopSwitchStatus.checking ||
        state.status == ShopSwitchStatus.idle ||
        state.status == ShopSwitchStatus.switching) {
      final label = state.status == ShopSwitchStatus.switching
          ? s.t(
              'Clearing previous shop data and preparing your shop...',
              'කලින් කඩේ data clear කරලා අලුත් කඩේ සූදානම් කරමින්...',
            )
          : s.t('Checking account...', 'Account පරීක්ෂා කරමින්...');
      return Scaffold(
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const CircularProgressIndicator(color: AppTheme.primaryGreen),
                const SizedBox(height: 16),
                Text(
                  label,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 14.5,
                    fontWeight: FontWeight.w600,
                    color: AppTheme.textSecondary,
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    final hasUnsynced = state.pendingUnsyncedCount > 0;
    final prevLabel = (state.previousEmail != null &&
            state.previousEmail!.isNotEmpty)
        ? state.previousEmail!
        : 'Previous Shop';
    final nextLabel = (state.newEmail != null && state.newEmail!.isNotEmpty)
        ? state.newEmail!
        : user.email;

    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 440),
              child: Card(
                child: Padding(
                  padding: const EdgeInsets.all(22),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Center(
                        child: Container(
                          width: 64,
                          height: 64,
                          decoration: BoxDecoration(
                            color: hasUnsynced
                                ? AppTheme.dangerBg
                                : AppTheme.warningBg,
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: Icon(
                            Icons.swap_horiz_rounded,
                            size: 34,
                            color: hasUnsynced
                                ? AppTheme.dangerFg
                                : AppTheme.warningFg,
                          ),
                        ),
                      ),
                      const SizedBox(height: 16),
                      Text(
                        s.t('Different Shop Account!', 'වෙනත් කඩේක Account එකක්!'),
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.w800,
                          color: AppTheme.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        s.t(
                          'This device holds local data from another shop account. '
                              'To keep products and bills separate, previous local data must be cleared before switching.',
                          'මේ phone එකේ කලින් වෙනත් කඩේක data save වෙලා තියෙනවා. '
                              'Products සහ බිල් මිශ්‍ර නොවෙන්න, අලුත් කඩේට මාරු වෙද්දි පරණ local data clear කළ යුතුයි.',
                        ),
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          fontSize: 13.5,
                          color: AppTheme.textSecondary,
                          height: 1.45,
                        ),
                      ),
                      const SizedBox(height: 18),

                      // Account comparison card
                      Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: AppTheme.surfaceBg,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: AppTheme.borderSubtle),
                        ),
                        child: Column(
                          children: [
                            _AccountRow(
                              label: s.t(
                                'Previous Shop (Local Data)',
                                'කලින් කඩේ (Local Data)',
                              ),
                              email: prevLabel,
                              icon: Icons.storefront_outlined,
                              color: AppTheme.textSecondary,
                            ),
                            const Padding(
                              padding: EdgeInsets.symmetric(vertical: 8),
                              child: Divider(height: 1),
                            ),
                            _AccountRow(
                              label: s.t(
                                'New Shop (Signing In)',
                                'අලුත් කඩේ (Signing In)',
                              ),
                              email: nextLabel,
                              icon: Icons.login_rounded,
                              color: AppTheme.primaryGreen,
                            ),
                          ],
                        ),
                      ),

                      const SizedBox(height: 14),

                      // Local data status banner
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: hasUnsynced
                              ? AppTheme.dangerBg
                              : AppTheme.primaryLight,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Icon(
                              hasUnsynced
                                  ? Icons.warning_amber_rounded
                                  : Icons.info_outline_rounded,
                              size: 20,
                              color: hasUnsynced
                                  ? AppTheme.dangerFg
                                  : AppTheme.primaryDark,
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                hasUnsynced
                                    ? s.t(
                                        'Warning! The previous shop has ${state.pendingUnsyncedCount} unsynced items '
                                            '(${state.localRecordCount} total records). Switching now will permanently lose unsynced data!',
                                        'අවවාදයයි! කලින් කඩේ Cloud Backup නොකළ items '
                                            '${state.pendingUnsyncedCount}ක් තියෙනවා '
                                            '(මුළු records ${state.localRecordCount}). '
                                            'දැන් මාරු වුණොත් backup නොකළ data ස්ථිරවම නැති වෙනවා!',
                                      )
                                    : s.t(
                                        'All ${state.localRecordCount} records from the previous shop are synced to Cloud. '
                                            'Switching will auto-restore the new shop backup from Cloud.',
                                        'කලින් කඩේ records ${state.localRecordCount}ක් '
                                            'Cloud එකට sync කරලා තියෙනවා. අලුත් කඩේට මාරු වුණාම '
                                            'එහි Cloud backup එක auto-restore වෙනවා.',
                                      ),
                                style: TextStyle(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w600,
                                  color: hasUnsynced
                                      ? AppTheme.dangerFg
                                      : AppTheme.primaryDark,
                                  height: 1.4,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),

                      if (state.errorMessage != null) ...[
                        const SizedBox(height: 12),
                        Container(
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: AppTheme.dangerBg,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Text(
                            state.errorMessage!,
                            style: const TextStyle(
                              fontSize: 12.5,
                              color: AppTheme.dangerFg,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ],

                      const SizedBox(height: 20),

                      FilledButton.icon(
                        onPressed: () => _onConfirmSwitch(context, ref, state),
                        style: FilledButton.styleFrom(
                          backgroundColor: hasUnsynced
                              ? AppTheme.dangerFg
                              : AppTheme.primaryGreen,
                          minimumSize: const Size(double.infinity, 48),
                        ),
                        icon: const Icon(Icons.cleaning_services_rounded,
                            size: 19),
                        label: Text(
                          s.t(
                            'Clear Old Data & Switch',
                            'පරණ Data මකා මාරු වන්න',
                          ),
                        ),
                      ),
                      const SizedBox(height: 10),
                      OutlinedButton.icon(
                        onPressed: () => _onCancelAndSignOut(context, ref),
                        style: OutlinedButton.styleFrom(
                          minimumSize: const Size(double.infinity, 46),
                        ),
                        icon: const Icon(Icons.logout_rounded, size: 18),
                        label: Text(
                          s.t('Cancel & Sign Out', 'අවලංගු කර ඉවත් වන්න'),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _AccountRow extends StatelessWidget {
  final String label;
  final String email;
  final IconData icon;
  final Color color;

  const _AccountRow({
    required this.label,
    required this.email,
    required this.icon,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(icon, color: color, size: 22),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: const TextStyle(
                  fontSize: 11.5,
                  color: AppTheme.textSecondary,
                ),
              ),
              Text(
                email,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  color: AppTheme.textPrimary,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
