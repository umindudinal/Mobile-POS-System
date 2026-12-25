import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/l10n/app_language_provider.dart';
import '../../core/theme/app_theme.dart';
import '../../features/settings/providers/owner_pin_provider.dart';
import 'pin_pad_dialog.dart';

/// Protects owner-only screens (Reports, Settings, Product Editor) when
/// Cashier Mode is active or Whole-App Lock is locked.
class OwnerLockGate extends ConsumerWidget {
  final String screenTitle;
  final String lockedDescription;
  final Widget child;

  const OwnerLockGate({
    super.key,
    required this.screenTitle,
    required this.lockedDescription,
    required this.child,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final pinState = ref.watch(ownerPinProvider);
    final s = ref.watch(appStringsProvider);
    if (!pinState.isCashierRestricted && !pinState.isLocked) {
      return child;
    }

    return Scaffold(
      appBar: AppBar(
        title: Text(screenTitle),
        actions: const [
          OwnerLockActionButton(),
        ],
      ),
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(28),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 360),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (pinState.isCashierRestricted) ...[
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: AppTheme.warningBg,
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(
                        color: AppTheme.warningFg.withValues(alpha: 0.25),
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(
                          Icons.badge_outlined,
                          size: 15,
                          color: AppTheme.warningFg,
                        ),
                        const SizedBox(width: 6),
                        Text(
                          s.t('Cashier Mode Active', 'Cashier Mode සක්‍රීයයි'),
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: AppTheme.warningFg,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                ],
                Container(
                  width: 78,
                  height: 78,
                  decoration: BoxDecoration(
                    color: AppTheme.warningBg,
                    borderRadius: BorderRadius.circular(24),
                  ),
                  child: const Icon(
                    Icons.lock_person_rounded,
                    size: 40,
                    color: AppTheme.warningFg,
                  ),
                ),
                const SizedBox(height: 18),
                Text(
                  s.t('Owner Access Only', 'අයිතිකරුට පමණයි (Owner Only)'),
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 19,
                    fontWeight: FontWeight.w800,
                    color: AppTheme.textPrimary,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  lockedDescription,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 13.5,
                    color: AppTheme.textSecondary,
                    height: 1.45,
                  ),
                ),
                const SizedBox(height: 22),
                SizedBox(
                  width: double.infinity,
                  height: 50,
                  child: FilledButton.icon(
                    onPressed: () {
                      PinPadDialog.showVerify(
                        context,
                        ref,
                        title: s.t(
                          'Unlock $screenTitle',
                          '$screenTitle විවෘත කරන්න',
                        ),
                      );
                    },
                    icon: const Icon(Icons.lock_open_rounded, size: 20),
                    label: Text(
                      s.t('Enter Owner PIN', 'Owner PIN ඇතුළත් කරන්න'),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// AppBar action for switching between Cashier Mode and Owner Mode (when
/// Cashier Mode is enabled), or locking the whole POS (when Whole-App PIN
/// Lock is enabled).
class OwnerLockActionButton extends ConsumerWidget {
  const OwnerLockActionButton({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final pinState = ref.watch(ownerPinProvider);
    final s = ref.watch(appStringsProvider);

    if (!pinState.isEnabled) {
      return const SizedBox.shrink();
    }

    if (pinState.cashierModeEnabled) {
      final isRestricted = pinState.isCashierRestricted;
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 2),
        child: Tooltip(
          message: isRestricted
              ? s.t(
                  'Cashier Mode — Tap to unlock Owner Mode',
                  'Cashier Mode — Owner Mode විවෘත කිරීමට tap කරන්න',
                )
              : s.t(
                  'Owner Mode — Tap to return to Cashier Mode',
                  'Owner Mode — නැවත Cashier Mode වෙත යාමට tap කරන්න',
                ),
          child: InkWell(
            borderRadius: BorderRadius.circular(20),
            onTap: () async {
              if (isRestricted) {
                final unlocked = await PinPadDialog.showVerify(
                  context,
                  ref,
                  title: s.t('Unlock Owner Mode', 'Owner Mode විවෘත කරන්න'),
                  subtitle: s.t(
                    'Enter 4-digit Owner PIN to access Cost, Profit, Reports & Settings',
                    'ගත්ත මිල, ලාභය, වාර්තා සහ Settings බැලීමට Owner PIN එක ඇතුළත් කරන්න',
                  ),
                );
                if (unlocked && context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      backgroundColor: AppTheme.primaryGreen,
                      duration: const Duration(seconds: 2),
                      content: Text(
                        s.t('Owner Mode unlocked!', 'Owner Mode විවෘත කළා!'),
                      ),
                    ),
                  );
                }
              } else {
                ref.read(ownerPinProvider.notifier).lock();
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    backgroundColor: AppTheme.warningFg,
                    duration: const Duration(seconds: 2),
                    content: Text(
                      s.t(
                        'Switched to Cashier Mode',
                        'Cashier Mode වෙත මාරු විය',
                      ),
                    ),
                  ),
                );
              }
            },
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                color:
                    isRestricted ? AppTheme.warningBg : AppTheme.primaryLight,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(
                  color: (isRestricted
                          ? AppTheme.warningFg
                          : AppTheme.primaryGreen)
                      .withValues(alpha: 0.35),
                ),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    isRestricted
                        ? Icons.badge_outlined
                        : Icons.verified_user_rounded,
                    size: 15,
                    color: isRestricted
                        ? AppTheme.warningFg
                        : AppTheme.primaryDark,
                  ),
                  const SizedBox(width: 4),
                  Text(
                    isRestricted
                        ? s.t('Cashier', 'සේවක')
                        : s.t('Owner', 'අයිතිකරු'),
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w800,
                      color: isRestricted
                          ? AppTheme.warningFg
                          : AppTheme.primaryDark,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }

    if (!pinState.isUnlocked) {
      return const SizedBox.shrink();
    }

    return IconButton(
      icon: const Icon(
        Icons.lock_outline_rounded,
        color: AppTheme.warningFg,
      ),
      tooltip: s.t('Lock POS', 'POS Lock කරන්න'),
      onPressed: () {
        ref.read(ownerPinProvider.notifier).lock();
      },
    );
  }
}
