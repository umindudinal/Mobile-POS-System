import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/theme/app_theme.dart';
import '../../../shared/widgets/owner_lock_gate.dart';
import '../../../shared/widgets/pin_pad_dialog.dart';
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
  String _formatLockDelay(int seconds) {
    if (seconds <= 0) return 'එසැණින්';
    if (seconds < 60) return 'තත්පර $seconds කින්';
    final mins = seconds ~/ 60;
    return 'විනාඩි $mins කින්';
  }

  Future<void> _toggleOwnerPin(bool enable) async {
    if (enable) {
      final newPin = await PinPadDialog.showCreate(
        context,
        title: 'Set 4-Digit Owner PIN',
      );
      if (newPin != null) {
        await ref.read(ownerPinProvider.notifier).setPin(newPin);
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              backgroundColor: AppTheme.primaryGreen,
              content: Text('Owner PIN Lock සක්‍රීය කළා!'),
            ),
          );
        }
      }
    } else {
      final verified = await PinPadDialog.showVerify(
        context,
        ref,
        title: 'Disable Owner PIN',
        subtitle: 'PIN Lock ඉවත් කිරීමට දැනට ඇති PIN එක ඇතුළත් කරන්න',
        unlockSession: false,
      );
      if (verified) {
        await ref.read(ownerPinProvider.notifier).disablePin();
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Owner PIN Lock OFF කළා.')),
          );
        }
      }
    }
  }

  Future<void> _changeOwnerPin() async {
    final verified = await PinPadDialog.showVerify(
      context,
      ref,
      title: 'Current Owner PIN',
      subtitle: 'දැනට ඇති Owner PIN එක ඇතුළත් කරන්න',
      unlockSession: false,
    );
    if (!verified || !mounted) return;

    final newPin = await PinPadDialog.showCreate(
      context,
      title: 'New 4-Digit Owner PIN',
    );
    if (newPin != null) {
      await ref.read(ownerPinProvider.notifier).setPin(newPin);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            backgroundColor: AppTheme.primaryGreen,
            content: Text('Owner PIN සාර්ථකව වෙනස් කළා!'),
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final pinState = ref.watch(ownerPinProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Security & Privacy'),
        actions: const [
          OwnerLockActionButton(),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
        children: [
          SettingsSectionCard(
            title: 'POS App PIN Lock (Auto-Lock)',
            subtitle:
                'App එකෙන් එළියට ගියොත් හෝ phone screen එක off වුණොත් ස්වයංක්‍රීයව POS එක PIN එකකින් lock වෙනවා',
            icon: Icons.lock_clock_rounded,
            children: [
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(
                  pinState.isEnabled
                      ? 'App PIN Lock Active'
                      : 'Enable 4-Digit POS PIN Lock',
                  style: const TextStyle(
                    fontSize: 14.5,
                    fontWeight: FontWeight.w700,
                    color: AppTheme.textPrimary,
                  ),
                ),
                subtitle: Text(
                  pinState.isEnabled
                      ? (pinState.autoLockSeconds <= 0
                          ? 'App එකෙන් එළියට ගිය ගමන් (Immediately) auto-lock වෙනවා'
                          : 'Screen off / app background වෙලා ${_formatLockDelay(pinState.autoLockSeconds)} auto-lock වෙනවා')
                      : 'App එකට 4-digit PIN lock එකක් සහ auto-lock දාන්න',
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
                const Text(
                  'Auto-Lock Timer (Screen off / Background)',
                  style: TextStyle(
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
                    for (final opt in const [
                      (0, 'Immediately'),
                      (30, '30 sec'),
                      (60, '1 min'),
                      (300, '5 min'),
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
                        label: const Text('Change PIN'),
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
                        label: const Text('Lock Now'),
                      ),
                    ),
                  ],
                ),
              ],
            ],
          ),
          const SizedBox(height: 14),
          const SettingsSectionCard(
            title: 'Data Privacy & Multi-Shop Isolation',
            subtitle: 'ඔබේ කඩේ දත්ත ආරක්ෂා වන ආකාරය',
            icon: Icons.verified_user_outlined,
            children: [
              _PrivacyInfoRow(
                icon: Icons.shield_outlined,
                title: 'Per-Shop Cloud Isolation (RLS)',
                description:
                    'ඔබේ Cloud Backup දත්ත ඔබේ account එකට පමණක් සීමා වන අතර වෙනත් කඩවල් වලට බලන්න බැහැ.',
              ),
              SizedBox(height: 12),
              _PrivacyInfoRow(
                icon: Icons.swap_horiz_rounded,
                title: 'Safe Multi-Shop Account Guard',
                description:
                    'වෙනත් කඩේක account එකකින් log වෙනකොට පරණ කඩේ unsynced data තියෙනවා නම් warning පෙන්නලා data මිශ්‍ර වීම වළක්වනවා.',
              ),
              SizedBox(height: 12),
              _PrivacyInfoRow(
                icon: Icons.password_rounded,
                title: 'PIN Recovery Protection',
                description:
                    'PIN එක අමතක වුණොත් ඔබේ Shop Account password එක මඟින් ආරක්ෂිතව unlock කරගන්න පුළුවන්.',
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
