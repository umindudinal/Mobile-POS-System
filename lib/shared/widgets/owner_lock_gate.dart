import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/theme/app_theme.dart';
import '../../features/settings/providers/owner_pin_provider.dart';
import 'pin_pad_dialog.dart';

/// Protects owner-only screens (Products, Reports) when Owner PIN is enabled
/// and currently locked (Cashier Mode).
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
    if (!pinState.isLocked) {
      return child;
    }

    return Scaffold(
      appBar: AppBar(
        title: Text(screenTitle),
      ),
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(28),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 340),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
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
                const Text(
                  'Owner Access Only',
                  style: TextStyle(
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
                        title: 'Unlock $screenTitle',
                      );
                    },
                    icon: const Icon(Icons.lock_open_rounded, size: 20),
                    label: const Text('Enter Owner PIN'),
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

/// Small AppBar button visible when Owner PIN is enabled & currently unlocked,
/// allowing the owner to lock back into Cashier Mode with 1 tap.
class OwnerLockActionButton extends ConsumerWidget {
  const OwnerLockActionButton({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final pinState = ref.watch(ownerPinProvider);
    if (!pinState.isEnabled || !pinState.isUnlocked) {
      return const SizedBox.shrink();
    }

    return IconButton(
      icon: const Icon(
        Icons.lock_outline_rounded,
        color: AppTheme.warningFg,
      ),
      tooltip: 'Lock POS',
      onPressed: () {
        ref.read(ownerPinProvider.notifier).lock();
      },
    );
  }
}
