import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/l10n/app_language_provider.dart';
import '../../../core/theme/app_theme.dart';
import '../../../shared/widgets/empty_state.dart';
import '../../../shared/widgets/owner_lock_gate.dart';
import '../../../shared/widgets/pin_pad_dialog.dart';
import '../providers/owner_pin_provider.dart';
import '../providers/staff_cashiers_provider.dart';

class StaffManagementScreen extends ConsumerWidget {
  const StaffManagementScreen({super.key});

  Future<void> _enableCashierModeQuick(
    BuildContext context,
    WidgetRef ref,
  ) async {
    final s = ref.read(appStringsProvider);
    final pinState = ref.read(ownerPinProvider);
    if (!pinState.isEnabled) {
      final newPin = await PinPadDialog.showCreate(
        context,
        title: s.t('Set 4-Digit Owner PIN', '4-Digit Owner PIN එකක් දාන්න'),
      );
      if (newPin == null) return;
      await ref.read(ownerPinProvider.notifier).setPin(newPin);
    }
    await ref.read(ownerPinProvider.notifier).setCashierMode(true);
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: AppTheme.primaryGreen,
          content: Text(
            s.t('Cashier Mode enabled!', 'Cashier Mode සක්‍රීය කළා!'),
          ),
        ),
      );
    }
  }

  Future<void> _openAddOrEditDialog(
    BuildContext context,
    WidgetRef ref, {
    StaffCashier? existing,
  }) async {
    final saved = await showDialog<bool>(
      context: context,
      builder: (_) => _CashierFormDialog(existing: existing),
    );
    if (saved == true && context.mounted) {
      final s = ref.read(appStringsProvider);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: AppTheme.primaryGreen,
          content: Text(
            existing == null
                ? s.t('Cashier added!', 'නව Cashier එකතු කළා!')
                : s.t('Cashier updated!', 'Cashier තොරතුරු update කළා!'),
          ),
        ),
      );
    }
  }

  Future<void> _confirmDelete(
    BuildContext context,
    WidgetRef ref,
    StaffCashier cashier,
  ) async {
    final s = ref.read(appStringsProvider);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogCtx) => AlertDialog(
        title: Text(
          s.t('Remove Cashier?', 'Cashier ඉවත් කරන්නද?'),
          style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
        ),
        content: Text(
          s.t(
            'Remove "${cashier.name}"? Past bills recorded under this name will remain in reports.',
            '"${cashier.name}" ඉවත් කරන්නද? මීට පෙර දැමූ බිල් සහ වාර්තා වල නම එලෙසම පවතී.',
          ),
          style: const TextStyle(fontSize: 13.5, color: AppTheme.textSecondary),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogCtx, false),
            child: Text(s.cancel),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppTheme.dangerFg),
            onPressed: () => Navigator.pop(dialogCtx, true),
            child: Text(s.t('Remove', 'ඉවත් කරන්න')),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    await ref.read(staffCashiersProvider.notifier).deleteCashier(cashier.id);
  }

  Future<void> _startShiftForCashier(
    BuildContext context,
    WidgetRef ref,
    StaffCashier cashier,
  ) async {
    final s = ref.read(appStringsProvider);
    final pinState = ref.read(ownerPinProvider);
    if (!pinState.isEnabled) {
      final newPin = await PinPadDialog.showCreate(
        context,
        title: s.t('Set 4-Digit Owner PIN First', 'පළමුව Owner PIN එක දාන්න'),
      );
      if (newPin == null) return;
      await ref.read(ownerPinProvider.notifier).setPin(newPin);
    }
    if (!ref.read(ownerPinProvider).cashierModeEnabled) {
      await ref.read(ownerPinProvider.notifier).setCashierMode(true);
    }
    await ref
        .read(staffCashiersProvider.notifier)
        .selectCashierDirect(cashier.id);
    ref.read(ownerPinProvider.notifier).lock();
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        backgroundColor: AppTheme.warningFg,
        content: Text(
          s.t(
            'Counter handed over to ${cashier.name} (Cashier Mode)',
            '${cashier.name} වෙත Cashier Mode භාර දෙන ලදී',
          ),
        ),
      ),
    );
    Navigator.of(context).popUntil((route) => route.isFirst);
  }

  String _initials(String name) {
    final parts = name.trim().split(RegExp(r'\s+'));
    if (parts.isEmpty || parts.first.isEmpty) return '?';
    if (parts.length == 1) return parts.first[0].toUpperCase();
    return '${parts.first[0]}${parts[1][0]}'.toUpperCase();
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(appStringsProvider);
    final pinState = ref.watch(ownerPinProvider);
    final staffState = ref.watch(staffCashiersProvider);
    final title = s.t('Staff & Cashiers', 'සේවකයින් (Cashiers)');

    return OwnerLockGate(
      screenTitle: title,
      lockedDescription: s.t(
        'Only the Owner can add, edit, or remove cashiers and reset cashier PINs.',
        'සේවකයින් එකතු කිරීම, PIN වෙනස් කිරීම සහ ඉවත් කිරීම අයිතිකරුට පමණක් සීමා වේ.',
      ),
      child: Scaffold(
        appBar: AppBar(
          title: Text(title),
          actions: const [
            OwnerLockActionButton(),
          ],
        ),
        floatingActionButton: FloatingActionButton.extended(
          heroTag: 'add_cashier_fab',
          onPressed: () => _openAddOrEditDialog(context, ref),
          icon: const Icon(Icons.person_add_alt_1_rounded),
          label: Text(s.t('Add Cashier', 'Cashier එකතු කරන්න')),
        ),
        body: Column(
          children: [
            if (!pinState.cashierModeEnabled)
              Container(
                width: double.infinity,
                color: AppTheme.warningBg,
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 10,
                ),
                child: Row(
                  children: [
                    const Icon(
                      Icons.info_outline_rounded,
                      size: 19,
                      color: AppTheme.warningFg,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        s.t(
                          'Enable Cashier Mode so cashiers use their PIN while Cost, Profit & Reports stay hidden.',
                          'Cashier ලාට PIN වලින් log වී ලාභය සහ වාර්තා සඟවා තැබීමට Cashier Mode සක්‍රීය කරන්න.',
                        ),
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: AppTheme.warningFg,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    FilledButton.tonal(
                      onPressed: () => _enableCashierModeQuick(context, ref),
                      style: FilledButton.styleFrom(
                        backgroundColor: Colors.white,
                        foregroundColor: AppTheme.warningFg,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 6,
                        ),
                        minimumSize: Size.zero,
                      ),
                      child: Text(
                        s.t('Enable', 'ON කරන්න'),
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            Expanded(
              child: staffState.cashiers.isEmpty
                  ? EmptyState(
                      icon: Icons.groups_2_outlined,
                      title: s.t(
                        'No Cashiers Added Yet',
                        'තවම Cashiers ලා එකතු කරලා නෑ',
                      ),
                      subtitle: s.t(
                        'Add each cashier with their own 4-digit PIN to track bills and daily sales per staff member.',
                        'හැම සේවකයෙකුටම වෙනම නමක් සහ 4-digit PIN එකක් දාලා එයාලා දාන බිල් හා දෛනික විකුණුම් වෙන වෙනම බලන්න.',
                      ),
                      actionLabel: s.t('Add First Cashier', 'පළමු Cashier එකතු කරන්න'),
                      actionIcon: Icons.person_add_alt_1_rounded,
                      onAction: () => _openAddOrEditDialog(context, ref),
                    )
                  : ListView.separated(
                      padding: const EdgeInsets.fromLTRB(16, 16, 16, 92),
                      itemCount: staffState.cashiers.length,
                      separatorBuilder: (_, _) => const SizedBox(height: 10),
                      itemBuilder: (context, index) {
                        final cashier = staffState.cashiers[index];
                        final isOnCounter =
                            staffState.activeCashierId == cashier.id &&
                                cashier.isActive;

                        return Card(
                          child: Padding(
                            padding: const EdgeInsets.all(14),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    CircleAvatar(
                                      radius: 22,
                                      backgroundColor: cashier.isActive
                                          ? AppTheme.primaryLight
                                          : AppTheme.surfaceBg,
                                      child: Text(
                                        _initials(cashier.name),
                                        style: TextStyle(
                                          fontWeight: FontWeight.w800,
                                          color: cashier.isActive
                                              ? AppTheme.primaryDark
                                              : AppTheme.textSecondary,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Row(
                                            children: [
                                              Flexible(
                                                child: Text(
                                                  cashier.name,
                                                  maxLines: 1,
                                                  overflow:
                                                      TextOverflow.ellipsis,
                                                  style: const TextStyle(
                                                    fontSize: 15.5,
                                                    fontWeight: FontWeight.w800,
                                                    color: AppTheme.textPrimary,
                                                  ),
                                                ),
                                              ),
                                              const SizedBox(width: 8),
                                              Container(
                                                padding:
                                                    const EdgeInsets.symmetric(
                                                  horizontal: 8,
                                                  vertical: 2,
                                                ),
                                                decoration: BoxDecoration(
                                                  color: isOnCounter
                                                      ? AppTheme.warningBg
                                                      : cashier.isActive
                                                          ? AppTheme
                                                              .primaryLight
                                                          : AppTheme.surfaceBg,
                                                  borderRadius:
                                                      BorderRadius.circular(10),
                                                ),
                                                child: Text(
                                                  isOnCounter
                                                      ? s.t(
                                                          'Assigned',
                                                          'පත් කර ඇත',
                                                        )
                                                      : cashier.isActive
                                                          ? s.t('Active', 'සක්‍රීයයි')
                                                          : s.t('Disabled', 'අක්‍රීයයි'),
                                                  style: TextStyle(
                                                    fontSize: 10.5,
                                                    fontWeight: FontWeight.w800,
                                                    color: isOnCounter
                                                        ? AppTheme.warningFg
                                                        : cashier.isActive
                                                            ? AppTheme
                                                                .primaryDark
                                                            : AppTheme
                                                                .textSecondary,
                                                  ),
                                                ),
                                              ),
                                            ],
                                          ),
                                          const SizedBox(height: 2),
                                          Text(
                                            s.t(
                                              '4-digit Cashier PIN set • Counter Billing Access',
                                              '4-digit Cashier PIN සකසා ඇත • බිල් දැමීමේ අවසරය',
                                            ),
                                            style: const TextStyle(
                                              fontSize: 12,
                                              color: AppTheme.textSecondary,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    Switch(
                                      value: cashier.isActive,
                                      activeTrackColor: AppTheme.primaryGreen,
                                      onChanged: (val) {
                                        ref
                                            .read(
                                              staffCashiersProvider.notifier,
                                            )
                                            .updateCashier(
                                              id: cashier.id,
                                              isActive: val,
                                            );
                                      },
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 10),
                                const Divider(height: 1),
                                const SizedBox(height: 8),
                                Row(
                                  children: [
                                    if (cashier.isActive)
                                      Expanded(
                                        child: FilledButton.tonalIcon(
                                          onPressed: () =>
                                              _startShiftForCashier(
                                            context,
                                            ref,
                                            cashier,
                                          ),
                                          style: FilledButton.styleFrom(
                                            backgroundColor: AppTheme.warningBg,
                                            foregroundColor: AppTheme.warningFg,
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 10,
                                              vertical: 8,
                                            ),
                                          ),
                                          icon: const Icon(
                                            Icons.badge_outlined,
                                            size: 16,
                                          ),
                                          label: Text(
                                            s.t('Start Shift', 'Shift ආරම්භ කරන්න'),
                                            style: const TextStyle(
                                              fontSize: 12.5,
                                              fontWeight: FontWeight.w700,
                                            ),
                                          ),
                                        ),
                                      ),
                                    if (cashier.isActive)
                                      const SizedBox(width: 8),
                                    OutlinedButton.icon(
                                      onPressed: () => _openAddOrEditDialog(
                                        context,
                                        ref,
                                        existing: cashier,
                                      ),
                                      style: OutlinedButton.styleFrom(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 12,
                                          vertical: 8,
                                        ),
                                      ),
                                      icon: const Icon(
                                        Icons.edit_outlined,
                                        size: 16,
                                      ),
                                      label: Text(
                                        s.t('Edit / PIN', 'වෙනස් කරන්න'),
                                        style: const TextStyle(fontSize: 12.5),
                                      ),
                                    ),
                                    const SizedBox(width: 6),
                                    IconButton(
                                      tooltip: s.t('Remove', 'ඉවත් කරන්න'),
                                      onPressed: () => _confirmDelete(
                                        context,
                                        ref,
                                        cashier,
                                      ),
                                      icon: const Icon(
                                        Icons.delete_outline_rounded,
                                        color: AppTheme.dangerFg,
                                        size: 20,
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CashierFormDialog extends ConsumerStatefulWidget {
  final StaffCashier? existing;

  const _CashierFormDialog({this.existing});

  @override
  ConsumerState<_CashierFormDialog> createState() => _CashierFormDialogState();
}

class _CashierFormDialogState extends ConsumerState<_CashierFormDialog> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameCtrl;
  final _pinCtrl = TextEditingController();
  final _confirmPinCtrl = TextEditingController();
  bool _obscurePin = true;
  bool _isSaving = false;

  bool get _isEdit => widget.existing != null;

  @override
  void initState() {
    super.initState();
    _nameCtrl = TextEditingController(text: widget.existing?.name ?? '');
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _pinCtrl.dispose();
    _confirmPinCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate() || _isSaving) return;
    setState(() => _isSaving = true);
    try {
      final name = _nameCtrl.text.trim();
      final pin = _pinCtrl.text.trim();
      final notifier = ref.read(staffCashiersProvider.notifier);

      if (_isEdit) {
        await notifier.updateCashier(
          id: widget.existing!.id,
          name: name,
          newPin: pin.isNotEmpty ? pin : null,
        );
      } else {
        await notifier.addCashier(name: name, pin: pin);
      }

      if (mounted) Navigator.pop(context, true);
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = ref.watch(appStringsProvider);
    final ownerPinState = ref.read(ownerPinProvider);
    final ownerPinNotifier = ref.read(ownerPinProvider.notifier);
    final staffNotifier = ref.read(staffCashiersProvider.notifier);

    return AlertDialog(
      title: Text(
        _isEdit
            ? s.t('Edit Cashier', 'Cashier තොරතුරු වෙනස් කරන්න')
            : s.t('Add New Cashier', 'නව Cashier එකතු කරන්න'),
        style: const TextStyle(fontSize: 17.5, fontWeight: FontWeight.w800),
      ),
      content: SingleChildScrollView(
        child: SizedBox(
          width: 320,
          child: Form(
            key: _formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                TextFormField(
                  controller: _nameCtrl,
                  autofocus: true,
                  textCapitalization: TextCapitalization.words,
                  decoration: InputDecoration(
                    labelText: s.t('Cashier Name', 'Cashier ගේ නම'),
                    hintText: s.t('e.g., Kasun, Nimali', 'උදා: කසුන්, නිමාලි'),
                    prefixIcon: const Icon(Icons.person_outline_rounded),
                  ),
                  validator: (val) {
                    if (val == null || val.trim().isEmpty) {
                      return s.t(
                        'Enter cashier name',
                        'Cashier ගේ නම ඇතුළත් කරන්න',
                      );
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 14),
                TextFormField(
                  controller: _pinCtrl,
                  keyboardType: TextInputType.number,
                  obscureText: _obscurePin,
                  maxLength: 4,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                  decoration: InputDecoration(
                    labelText: _isEdit
                        ? s.t(
                            'New 4-Digit PIN (Optional)',
                            'නව 4-Digit PIN (වෙනස් කිරීමට පමණක්)',
                          )
                        : s.t('4-Digit Cashier PIN', '4-Digit Cashier PIN'),
                    prefixIcon: const Icon(Icons.pin_outlined),
                    counterText: '',
                    suffixIcon: IconButton(
                      icon: Icon(
                        _obscurePin
                            ? Icons.visibility_outlined
                            : Icons.visibility_off_outlined,
                      ),
                      onPressed: () =>
                          setState(() => _obscurePin = !_obscurePin),
                    ),
                  ),
                  validator: (val) {
                    final pin = val?.trim() ?? '';
                    if (_isEdit && pin.isEmpty) return null;
                    if (pin.length != 4) {
                      return s.t(
                        'PIN must be exactly 4 digits',
                        'PIN එක ඉලක්කම් 4ක් විය යුතුය',
                      );
                    }
                    if (ownerPinState.isEnabled &&
                        ownerPinNotifier.verifyPin(pin)) {
                      return s.t(
                        'Cannot use the same PIN as the Owner PIN',
                        'Owner PIN එකම Cashier ට දෙන්න බැහැ',
                      );
                    }
                    if (staffNotifier.isPinUsedByOtherCashier(
                      pin,
                      excludeCashierId: widget.existing?.id,
                    )) {
                      return s.t(
                        'This PIN is already used by another cashier',
                        'මේ PIN එක වෙනත් Cashier කෙනෙක්ට දැනටමත් දීලා තියෙනවා',
                      );
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _confirmPinCtrl,
                  keyboardType: TextInputType.number,
                  obscureText: _obscurePin,
                  maxLength: 4,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                  decoration: InputDecoration(
                    labelText: s.t('Confirm 4-Digit PIN', 'PIN එක නැවත ඇතුළත් කරන්න'),
                    prefixIcon: const Icon(Icons.verified_user_outlined),
                    counterText: '',
                  ),
                  validator: (val) {
                    final pin = _pinCtrl.text.trim();
                    final confirm = val?.trim() ?? '';
                    if (_isEdit && pin.isEmpty && confirm.isEmpty) return null;
                    if (confirm != pin) {
                      return s.t(
                        'PINs do not match',
                        'PIN දෙක සමාන නෑ',
                      );
                    }
                    return null;
                  },
                ),
              ],
            ),
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _isSaving ? null : () => Navigator.pop(context, false),
          child: Text(s.cancel),
        ),
        FilledButton(
          onPressed: _isSaving ? null : _submit,
          child: Text(
            _isEdit ? s.t('Save Changes', 'සුරකින්න') : s.t('Add Cashier', 'එකතු කරන්න'),
          ),
        ),
      ],
    );
  }
}
