import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/l10n/app_language_provider.dart';
import '../../../core/theme/app_theme.dart';
import '../../../shared/widgets/owner_lock_gate.dart';
import '../../../shared/widgets/pin_pad_dialog.dart';
import '../../auth/presentation/reset_password_screen.dart';
import '../../auth/providers/auth_provider.dart';
import '../providers/owner_pin_provider.dart';
import 'widgets/receipt_preview_card.dart';

class SecuritySettingsScreen extends ConsumerStatefulWidget {
  const SecuritySettingsScreen({super.key});

  @override
  ConsumerState<SecuritySettingsScreen> createState() =>
      _SecuritySettingsScreenState();
}

class _SecuritySettingsScreenState
    extends ConsumerState<SecuritySettingsScreen> {
  String _formatLockDelay(int seconds, bool isSi) {
    if (seconds <= 0) return isSi ? 'එසැණින්' : 'immediately';
    if (seconds < 60) {
      return isSi ? 'තත්පර $seconds කින්' : 'after $seconds sec';
    }
    final mins = seconds ~/ 60;
    return isSi ? 'විනාඩි $mins කින්' : 'after $mins min';
  }

  Future<void> _toggleOwnerPin(bool enable) async {
    final s = ref.read(appStringsProvider);
    if (enable) {
      final newPin = await PinPadDialog.showCreate(
        context,
        title: s.t('Set 4-Digit Owner PIN', '4-Digit Owner PIN එකක් දාන්න'),
      );
      if (newPin != null) {
        await ref.read(ownerPinProvider.notifier).setPin(newPin);
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              backgroundColor: AppTheme.primaryGreen,
              content: Text(
                s.t('Owner PIN Lock enabled!', 'Owner PIN Lock සක්‍රීය කළා!'),
              ),
            ),
          );
        }
      }
    } else {
      final verified = await PinPadDialog.showVerify(
        context,
        ref,
        title: s.t('Disable Owner PIN', 'Owner PIN ඉවත් කරන්න'),
        subtitle: s.t(
          'Enter your current PIN to disable PIN Lock',
          'PIN Lock ඉවත් කිරීමට දැනට ඇති PIN එක ඇතුළත් කරන්න',
        ),
        unlockSession: false,
      );
      if (verified) {
        await ref.read(ownerPinProvider.notifier).disablePin();
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                s.t('Owner PIN Lock turned off.', 'Owner PIN Lock OFF කළා.'),
              ),
            ),
          );
        }
      }
    }
  }

  Future<void> _changeOwnerPin() async {
    final s = ref.read(appStringsProvider);
    final verified = await PinPadDialog.showVerify(
      context,
      ref,
      title: s.t('Current Owner PIN', 'දැනට ඇති Owner PIN එක'),
      subtitle: s.t(
        'Enter your current Owner PIN',
        'දැනට ඇති Owner PIN එක ඇතුළත් කරන්න',
      ),
      unlockSession: false,
    );
    if (!verified || !mounted) return;

    final newPin = await PinPadDialog.showCreate(
      context,
      title: s.t('New 4-Digit Owner PIN', 'නව 4-Digit Owner PIN එක'),
    );
    if (newPin != null) {
      await ref.read(ownerPinProvider.notifier).setPin(newPin);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: AppTheme.primaryGreen,
            content: Text(
              s.t('Owner PIN updated!', 'Owner PIN සාර්ථකව වෙනස් කළා!'),
            ),
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = ref.watch(appStringsProvider);
    final pinState = ref.watch(ownerPinProvider);

    return Scaffold(
      appBar: AppBar(
        title: Text(s.securityPrivacyTitle),
        actions: const [
          OwnerLockActionButton(),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
        children: [
          SettingsSectionCard(
            title: s.t('POS App PIN Lock (Auto-Lock)', 'POS App PIN Lock (Auto-Lock)'),
            subtitle: s.t(
              'Automatically locks the POS with your PIN when leaving the app or turning off the screen',
              'App එකෙන් එළියට ගියොත් හෝ phone screen එක off වුණොත් ස්වයංක්‍රීයව POS එක PIN එකකින් lock වෙනවා',
            ),
            icon: Icons.lock_clock_rounded,
            children: [
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(
                  pinState.isEnabled
                      ? s.t('App PIN Lock Active', 'App PIN Lock සක්‍රීයයි')
                      : s.t('Enable 4-Digit POS PIN Lock', '4-Digit POS PIN Lock සක්‍රීය කරන්න'),
                  style: const TextStyle(
                    fontSize: 14.5,
                    fontWeight: FontWeight.w700,
                    color: AppTheme.textPrimary,
                  ),
                ),
                subtitle: Text(
                  pinState.isEnabled
                      ? (pinState.autoLockSeconds <= 0
                          ? s.t(
                              'Auto-locks immediately when leaving the app',
                              'App එකෙන් එළියට ගිය ගමන් (Immediately) auto-lock වෙනවා',
                            )
                          : s.t(
                              'Auto-locks ${_formatLockDelay(pinState.autoLockSeconds, false)} in background',
                              'Screen off / app background වෙලා ${_formatLockDelay(pinState.autoLockSeconds, true)} auto-lock වෙනවා',
                            ))
                      : s.t(
                          'Protect your POS with a 4-digit PIN & auto-lock',
                          'App එකට 4-digit PIN lock එකක් සහ auto-lock දාන්න',
                        ),
                  style: const TextStyle(
                    fontSize: 12,
                    color: AppTheme.textSecondary,
                  ),
                ),
                value: pinState.isEnabled,
                activeTrackColor: AppTheme.primaryGreen,
                onChanged: _toggleOwnerPin,
              ),
              if (pinState.isEnabled) ...[
                const SizedBox(height: 8),
                Text(
                  s.t(
                    'Auto-Lock Timer (Screen off / Background)',
                    'Auto-Lock කාලය (Screen off / Background)',
                  ),
                  style: const TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                    color: AppTheme.textSecondary,
                  ),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  children: [
                    for (final opt in [
                      (0, s.t('Immediately', 'එසැණින්')),
                      (30, s.t('30 sec', 'තත්. 30')),
                      (60, s.t('1 min', 'විනාඩි 1')),
                      (300, s.t('5 min', 'විනාඩි 5')),
                    ])
                      ChoiceChip(
                        label: Text(opt.$2),
                        selected: pinState.autoLockSeconds == opt.$1,
                        showCheckmark: false,
                        visualDensity: VisualDensity.compact,
                        selectedColor: AppTheme.primaryGreen,
                        labelStyle: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                          color: pinState.autoLockSeconds == opt.$1
                              ? Colors.white
                              : AppTheme.textPrimary,
                        ),
                        onSelected: (_) {
                          ref
                              .read(ownerPinProvider.notifier)
                              .setAutoLockSeconds(opt.$1);
                        },
                      ),
                  ],
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: _changeOwnerPin,
                        icon: const Icon(Icons.pin_outlined, size: 18),
                        label: Text(s.t('Change PIN', 'PIN වෙනස් කරන්න')),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: FilledButton.tonalIcon(
                        onPressed: () {
                          ref.read(ownerPinProvider.notifier).lock();
                        },
                        style: FilledButton.styleFrom(
                          backgroundColor: AppTheme.warningBg,
                          foregroundColor: AppTheme.warningFg,
                        ),
                        icon: const Icon(Icons.lock_rounded, size: 18),
                        label: Text(s.t('Lock Now', 'දැන් Lock කරන්න')),
                      ),
                    ),
                  ],
                ),
              ],
            ],
          ),
          if (ref.watch(currentAuthUserProvider) != null) ...[
            const SizedBox(height: 14),
            SettingsSectionCard(
              title: s.t('Account Password', 'ගිණුමේ Password'),
              subtitle: s.t(
                'Update the password used to sign in to your shop account',
                'ඔබේ කඩේ ගිණුමට sign in වෙන password එක වෙනස් කරන්න',
              ),
              icon: Icons.key_rounded,
              children: [
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: AppTheme.primaryLight,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Icon(
                      Icons.lock_reset_rounded,
                      color: AppTheme.primaryGreen,
                    ),
                  ),
                  title: Text(
                    s.t('Change Account Password', 'Account Password වෙනස් කරන්න'),
                    style: const TextStyle(
                      fontSize: 14.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  subtitle: Text(
                    ref.watch(currentAuthUserProvider)!.email,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 12,
                      color: AppTheme.textSecondary,
                    ),
                  ),
                  trailing: const Icon(
                    Icons.chevron_right_rounded,
                    color: AppTheme.textSecondary,
                  ),
                  onTap: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) =>
                            const ResetPasswordScreen(isFromSettings: true),
                      ),
                    );
                  },
                ),
              ],
            ),
          ],
          const SizedBox(height: 14),
          SettingsSectionCard(
            title: s.t('Data Privacy & Multi-Shop Isolation', 'දත්ත ආරක්ෂාව'),
            subtitle: s.t(
              'How your shop data is kept private and secure',
              'ඔබේ කඩේ දත්ත ආරක්ෂා වන ආකාරය',
            ),
            icon: Icons.verified_user_outlined,
            children: [
              _PrivacyInfoRow(
                icon: Icons.shield_outlined,
                title: s.t(
                  'Per-Shop Cloud Isolation (RLS)',
                  'වෙන වෙනම Cloud ආරක්ෂාව (RLS)',
                ),
                description: s.t(
                  'Your cloud backups are isolated strictly to your account and cannot be viewed by other shops.',
                  'ඔබේ Cloud Backup දත්ත ඔබේ account එකට පමණක් සීමා වන අතර වෙනත් කඩවල් වලට බලන්න බැහැ.',
                ),
              ),
              const SizedBox(height: 12),
              _PrivacyInfoRow(
                icon: Icons.swap_horiz_rounded,
                title: s.t(
                  'Safe Multi-Shop Account Guard',
                  'Multi-Shop ගිණුම් ආරක්ෂාව',
                ),
                description: s.t(
                  'Warns before switching to a different shop account on this device so data never mixes.',
                  'වෙනත් කඩේක account එකකින් log වෙනකොට පරණ කඩේ unsynced data තියෙනවා නම් warning පෙන්නලා data මිශ්‍ර වීම වළක්වනවා.',
                ),
              ),
              const SizedBox(height: 12),
              _PrivacyInfoRow(
                icon: Icons.password_rounded,
                title: s.t('PIN Recovery Protection', 'PIN Reset ආරක්ෂාව'),
                description: s.t(
                  'If you forget your PIN, you can safely unlock and reset it using your Shop Account password.',
                  'PIN එක අමතක වුණොත් ඔබේ Shop Account password එක මඟින් ආරක්ෂිතව unlock කරගන්න පුළුවන්.',
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _PrivacyInfoRow extends StatelessWidget {
  final IconData icon;
  final String title;
  final String description;

  const _PrivacyInfoRow({
    required this.icon,
    required this.title,
    required this.description,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 34,
          height: 34,
          decoration: BoxDecoration(
            color: AppTheme.primaryLight,
            borderRadius: BorderRadius.circular(10),
          ),
          child: Icon(icon, size: 18, color: AppTheme.primaryGreen),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: const TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w700,
                  color: AppTheme.textPrimary,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                description,
                style: const TextStyle(
                  fontSize: 12,
                  color: AppTheme.textSecondary,
                  height: 1.35,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
