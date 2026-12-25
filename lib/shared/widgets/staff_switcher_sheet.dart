import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/l10n/app_language_provider.dart';
import '../../core/theme/app_theme.dart';
import '../../features/settings/presentation/staff_management_screen.dart';
import '../../features/settings/providers/owner_pin_provider.dart';
import '../../features/settings/providers/staff_cashiers_provider.dart';
import 'pin_pad_dialog.dart';

/// Bottom sheet allowing the Owner and Cashiers to switch shifts or modes
/// directly from the AppBar pill button.
class StaffSwitcherSheet extends ConsumerWidget {
  const StaffSwitcherSheet({super.key});

  static Future<void> show(BuildContext context) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => const StaffSwitcherSheet(),
    );
  }

  String _initials(String name) {
    final parts = name.trim().split(RegExp(r'\s+'));
    if (parts.isEmpty || parts.first.isEmpty) return '?';
    if (parts.length == 1) return parts.first[0].toUpperCase();
    return '${parts.first[0]}${parts[1][0]}'.toUpperCase();
  }

  Future<void> _unlockOwner(BuildContext context, WidgetRef ref) async {
    final s = ref.read(appStringsProvider);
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
      Navigator.pop(context);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: AppTheme.primaryGreen,
          duration: const Duration(seconds: 2),
          content: Text(s.t('Owner Mode unlocked!', 'Owner Mode විවෘත කළා!')),
        ),
      );
    }
  }

  Future<void> _selectCashier(
    BuildContext context,
    WidgetRef ref,
    StaffCashier cashier,
    bool isCurrentlyOwner,
  ) async {
    final s = ref.read(appStringsProvider);

    // If a Cashier is switching to another Cashier, verify the target Cashier's PIN
    if (!isCurrentlyOwner) {
      final verified = await showDialog<bool>(
        context: context,
        builder: (_) => CashierPinVerifyDialog(cashier: cashier),
      );
      if (verified != true || !context.mounted) return;
      Navigator.pop(context);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: AppTheme.warningFg,
          duration: const Duration(seconds: 2),
          content: Text(
            s.t(
              'Switched cashier to ${cashier.name}',
              'Cashier ලෙස ${cashier.name} මාරු විය',
            ),
          ),
        ),
      );
      return;
    }

    // Owner handing over counter directly to Cashier -> 1 tap!
    await ref
        .read(staffCashiersProvider.notifier)
        .selectCashierDirect(cashier.id);
    ref.read(ownerPinProvider.notifier).lock();
    if (context.mounted) {
      Navigator.pop(context);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: AppTheme.warningFg,
          duration: const Duration(seconds: 2),
          content: Text(
            s.t(
              'Switched to ${cashier.name} (Cashier Mode)',
              '${cashier.name} (Cashier Mode) වෙත මාරු විය',
            ),
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(appStringsProvider);
    final pinState = ref.watch(ownerPinProvider);
    final staffState = ref.watch(staffCashiersProvider);
    final activeCashiers = staffState.activeCashiers;
    final isRestricted = pinState.isCashierRestricted;
    final currentOperator = ref.watch(activeOperatorNameProvider);

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: AppTheme.borderSubtle,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: isRestricted
                          ? AppTheme.warningBg
                          : AppTheme.primaryLight,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Icon(
                      isRestricted
                          ? Icons.badge_outlined
                          : Icons.verified_user_rounded,
                      color: isRestricted
                          ? AppTheme.warningFg
                          : AppTheme.primaryGreen,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          s.t('Switch Operator / Mode', 'සේවකයා / Mode මාරු කරන්න'),
                          style: const TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.w800,
                            color: AppTheme.textPrimary,
                          ),
                        ),
                        Text(
                          isRestricted
                              ? s.t(
                                  'Active: $currentOperator (Cashier Mode)',
                                  'දැනට: $currentOperator (Cashier Mode)',
                                )
                              : s.t(
                                  'Active: Owner (Full Access)',
                                  'දැනට: අයිතිකරු (Owner Mode)',
                                ),
                          style: const TextStyle(
                            fontSize: 12.5,
                            color: AppTheme.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),

              // Owner Row
              Card(
                elevation: 0,
                color: !isRestricted ? AppTheme.primaryLight : AppTheme.surfaceBg,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                  side: BorderSide(
                    color: !isRestricted
                        ? AppTheme.primaryGreen
                        : AppTheme.borderSubtle,
                  ),
                ),
                child: ListTile(
                  leading: CircleAvatar(
                    backgroundColor: !isRestricted
                        ? AppTheme.primaryGreen
                        : AppTheme.primaryLight,
                    child: Icon(
                      Icons.verified_user_rounded,
                      color: !isRestricted ? Colors.white : AppTheme.primaryGreen,
                      size: 20,
                    ),
                  ),
                  title: Text(
                    s.t('Owner (Full Access)', 'අයිතිකරු (Owner Mode)'),
                    style: const TextStyle(
                      fontWeight: FontWeight.w800,
                      fontSize: 14.5,
                    ),
                  ),
                  subtitle: Text(
                    !isRestricted
                        ? s.t(
                            'Currently unlocked • Profit, Reports & Settings visible',
                            'දැනට විවෘතයි • ලාභය, වාර්තා සහ Settings පෙනේ',
                          )
                        : s.t(
                            'Enter 4-digit Owner PIN to unlock',
                            'විවෘත කිරීමට 4-digit Owner PIN එක ඇතුළත් කරන්න',
                          ),
                    style: const TextStyle(fontSize: 12),
                  ),
                  trailing: !isRestricted
                      ? Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: AppTheme.primaryGreen,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Text(
                            s.t('Active', 'සක්‍රීයයි'),
                            style: const TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              color: Colors.white,
                            ),
                          ),
                        )
                      : const Icon(Icons.lock_open_rounded,
                          color: AppTheme.primaryGreen),
                  onTap: isRestricted ? () => _unlockOwner(context, ref) : null,
                ),
              ),

              const SizedBox(height: 14),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    s.t('CASHIERS', 'සේවකයින් (CASHIERS)'),
                    style: const TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 0.7,
                      color: AppTheme.textSecondary,
                    ),
                  ),
                  if (!isRestricted)
                    TextButton.icon(
                      onPressed: () {
                        Navigator.pop(context);
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => const StaffManagementScreen(),
                          ),
                        );
                      },
                      style: TextButton.styleFrom(
                        padding: const EdgeInsets.symmetric(horizontal: 8),
                        minimumSize: Size.zero,
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      ),
                      icon: const Icon(Icons.manage_accounts_rounded, size: 16),
                      label: Text(
                        s.t('Manage Cashiers', 'සේවකයින් පාලනය'),
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 8),

              if (activeCashiers.isEmpty)
                Card(
                  elevation: 0,
                  color: AppTheme.warningBg,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                    side: BorderSide(
                      color: AppTheme.warningFg.withValues(alpha: 0.3),
                    ),
                  ),
                  child: ListTile(
                    leading: const CircleAvatar(
                      backgroundColor: Colors.white,
                      child: Icon(
                        Icons.badge_outlined,
                        color: AppTheme.warningFg,
                      ),
                    ),
                    title: Text(
                      s.t('Cashier Mode (General)', 'Cashier Mode (සාමාන්‍ය)'),
                      style: const TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 14,
                        color: AppTheme.warningFg,
                      ),
                    ),
                    subtitle: Text(
                      s.t(
                        'Add named cashiers in Settings → Staff & Cashiers',
                        'Settings → සේවකයින් වලින් Cashiers ලාගේ නම් සහ PIN add කරන්න',
                      ),
                      style: const TextStyle(fontSize: 11.5),
                    ),
                    trailing: !isRestricted
                        ? FilledButton.tonal(
                            onPressed: () {
                              ref.read(ownerPinProvider.notifier).lock();
                              Navigator.pop(context);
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
                            },
                            style: FilledButton.styleFrom(
                              backgroundColor: Colors.white,
                              foregroundColor: AppTheme.warningFg,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                              ),
                              minimumSize: const Size(0, 34),
                            ),
                            child: Text(
                              s.t('Switch', 'මාරු වන්න'),
                              style: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          )
                        : const Icon(Icons.check_circle_rounded,
                            color: AppTheme.warningFg),
                  ),
                )
              else
                ...activeCashiers.map((cashier) {
                  final isCurrentCashier = isRestricted &&
                      staffState.activeCashierId == cashier.id;
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Card(
                      elevation: 0,
                      color: isCurrentCashier
                          ? AppTheme.warningBg
                          : AppTheme.surfaceBg,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                        side: BorderSide(
                          color: isCurrentCashier
                              ? AppTheme.warningFg
                              : AppTheme.borderSubtle,
                        ),
                      ),
                      child: ListTile(
                        leading: CircleAvatar(
                          backgroundColor: isCurrentCashier
                              ? AppTheme.warningFg
                              : Colors.white,
                          child: Text(
                            _initials(cashier.name),
                            style: TextStyle(
                              fontWeight: FontWeight.w800,
                              color: isCurrentCashier
                                  ? Colors.white
                                  : AppTheme.textPrimary,
                            ),
                          ),
                        ),
                        title: Text(
                          cashier.name,
                          style: const TextStyle(
                            fontWeight: FontWeight.w800,
                            fontSize: 14.5,
                          ),
                        ),
                        subtitle: Text(
                          isCurrentCashier
                              ? s.t('Currently on counter', 'දැනට Counter එකේ සිටී')
                              : !isRestricted
                                  ? s.t(
                                      'Tap to hand over counter (Cashier Mode)',
                                      'Cashier Mode භාර දීමට tap කරන්න',
                                    )
                                  : s.t(
                                      'Tap & enter ${cashier.name}\'s PIN to switch',
                                      'මාරු වීමට ${cashier.name} ගේ PIN එක ඇතුළත් කරන්න',
                                    ),
                          style: const TextStyle(fontSize: 12),
                        ),
                        trailing: isCurrentCashier
                            ? Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 3,
                                ),
                                decoration: BoxDecoration(
                                  color: AppTheme.warningFg,
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: Text(
                                  s.t('Active', 'සක්‍රීයයි'),
                                  style: const TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w700,
                                    color: Colors.white,
                                  ),
                                ),
                              )
                            : Icon(
                                !isRestricted
                                    ? Icons.swap_horiz_rounded
                                    : Icons.pin_outlined,
                                color: AppTheme.warningFg,
                              ),
                        onTap: isCurrentCashier
                            ? null
                            : () => _selectCashier(
                                  context,
                                  ref,
                                  cashier,
                                  !isRestricted,
                                ),
                      ),
                    ),
                  );
                }),
              const SizedBox(height: 6),
              OutlinedButton.icon(
                onPressed: () {
                  Navigator.pop(context);
                  ref.read(ownerPinProvider.notifier).requireRoleSelection();
                },
                icon: const Icon(Icons.logout_rounded, size: 17),
                label: Text(
                  s.t(
                    'Role Selection Screen (End Shift)',
                    'Owner / Cashier තේරීමේ තිරයට යන්න (End Shift)',
                  ),
                  style: const TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class CashierPinVerifyDialog extends ConsumerStatefulWidget {
  final StaffCashier cashier;

  const CashierPinVerifyDialog({super.key, required this.cashier});

  @override
  ConsumerState<CashierPinVerifyDialog> createState() =>
      _CashierPinVerifyDialogState();
}

class _CashierPinVerifyDialogState
    extends ConsumerState<CashierPinVerifyDialog> {
  String _pin = '';
  String? _error;

  Future<void> _onDigit(String digit) async {
    if (_pin.length >= 4) return;
    setState(() {
      _error = null;
      _pin += digit;
    });

    if (_pin.length == 4) {
      final ok = await ref
          .read(staffCashiersProvider.notifier)
          .verifyAndSelectCashier(widget.cashier.id, _pin);
      if (!mounted) return;
      if (ok) {
        Navigator.pop(context, true);
      } else {
        final s = ref.read(appStringsProvider);
        setState(() {
          _error = s.t(
            'Incorrect PIN for ${widget.cashier.name}. Try again.',
            '${widget.cashier.name} ගේ PIN එක වැරදියි. නැවත උත්සාහ කරන්න.',
          );
          _pin = '';
        });
      }
    }
  }

  void _onBackspace() {
    if (_pin.isEmpty) return;
    setState(() {
      _error = null;
      _pin = _pin.substring(0, _pin.length - 1);
    });
  }

  void _onClear() {
    setState(() {
      _error = null;
      _pin = '';
    });
  }

  @override
  Widget build(BuildContext context) {
    final s = ref.watch(appStringsProvider);

    Widget keyBtn(String label, {VoidCallback? onTap, Widget? icon}) {
      return Expanded(
        child: Padding(
          padding: const EdgeInsets.all(5),
          child: Material(
            color: AppTheme.surfaceBg,
            borderRadius: BorderRadius.circular(14),
            child: InkWell(
              onTap: onTap ?? () => _onDigit(label),
              borderRadius: BorderRadius.circular(14),
              child: SizedBox(
                height: 50,
                child: Center(
                  child: icon ??
                      Text(
                        label,
                        style: const TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.w700,
                          color: AppTheme.textPrimary,
                        ),
                      ),
                ),
              ),
            ),
          ),
        ),
      );
    }

    return AlertDialog(
      insetPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 24),
      contentPadding: const EdgeInsets.fromLTRB(20, 20, 20, 12),
      content: SizedBox(
        width: 300,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: AppTheme.warningBg,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: const Icon(
                  Icons.badge_outlined,
                  color: AppTheme.warningFg,
                  size: 26,
                ),
              ),
              const SizedBox(height: 12),
              Text(
                widget.cashier.name,
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                  color: AppTheme.textPrimary,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                s.t(
                  'Enter ${widget.cashier.name}\'s 4-digit Cashier PIN',
                  '${widget.cashier.name} ගේ 4-digit Cashier PIN එක ඇතුළත් කරන්න',
                ),
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 12.5,
                  color: AppTheme.textSecondary,
                ),
              ),
              const SizedBox(height: 18),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: List.generate(4, (i) {
                  final filled = i < _pin.length;
                  return AnimatedContainer(
                    duration: const Duration(milliseconds: 140),
                    margin: const EdgeInsets.symmetric(horizontal: 8),
                    width: 16,
                    height: 16,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: filled
                          ? (_error != null
                              ? AppTheme.dangerFg
                              : AppTheme.warningFg)
                          : Colors.transparent,
                      border: Border.all(
                        color: _error != null
                            ? AppTheme.dangerFg
                            : filled
                                ? AppTheme.warningFg
                                : AppTheme.borderSubtle,
                        width: 2,
                      ),
                    ),
                  );
                }),
              ),
              if (_error != null) ...[
                const SizedBox(height: 10),
                Text(
                  _error!,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: AppTheme.dangerFg,
                  ),
                ),
              ],
              const SizedBox(height: 16),
              Column(
                children: [
                  Row(children: [keyBtn('1'), keyBtn('2'), keyBtn('3')]),
                  Row(children: [keyBtn('4'), keyBtn('5'), keyBtn('6')]),
                  Row(children: [keyBtn('7'), keyBtn('8'), keyBtn('9')]),
                  Row(
                    children: [
                      keyBtn(
                        'C',
                        onTap: _onClear,
                        icon: const Text(
                          'Clear',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                            color: AppTheme.textSecondary,
                          ),
                        ),
                      ),
                      keyBtn('0'),
                      keyBtn(
                        'del',
                        onTap: _onBackspace,
                        icon: const Icon(
                          Icons.backspace_outlined,
                          size: 20,
                          color: AppTheme.textPrimary,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Align(
                alignment: Alignment.centerRight,
                child: TextButton(
                  onPressed: () => Navigator.pop(context, false),
                  child: Text(s.cancel),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
