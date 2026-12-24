import 'dart:convert';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';
import '../../../core/network/connectivity_provider.dart';
import '../../../core/services/sync_service.dart';
import '../../../core/theme/app_theme.dart';
import '../../../shared/widgets/owner_lock_gate.dart';
import '../../../shared/widgets/pin_pad_dialog.dart';
import '../../../shared/widgets/primary_button.dart';
import '../../auth/providers/auth_provider.dart';
import '../../reports/providers/reports_provider.dart';
import '../providers/owner_pin_provider.dart';
import '../providers/shop_settings_provider.dart';
import 'printer_setup_screen.dart';

class SettingsScreen extends ConsumerStatefulWidget {
  const SettingsScreen({super.key});

  @override
  ConsumerState<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends ConsumerState<SettingsScreen> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameCtrl;
  late final TextEditingController _addressCtrl;
  late final TextEditingController _phoneCtrl;
  late final TextEditingController _footerCtrl;

  late int _paperWidthMm;
  late bool _autoPrint;
  String? _logoBase64;
  Uint8List? _logoBytes;
  bool _hasEdited = false;
  bool _isSaving = false;
  bool _isPickingLogo = false;
  bool _isBackingUp = false;
  bool _isRestoring = false;

  @override
  void initState() {
    super.initState();
    final settings = ref.read(shopSettingsProvider);
    _nameCtrl = TextEditingController(text: settings.shopName);
    _addressCtrl = TextEditingController(text: settings.shopAddress);
    _phoneCtrl = TextEditingController(text: settings.shopPhone);
    _footerCtrl = TextEditingController(text: settings.receiptFooter);
    _paperWidthMm = settings.paperWidthMm;
    _autoPrint = settings.autoPrintReceipt;
    _logoBase64 = settings.logoBase64;
    _logoBytes = settings.logoBytes;
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _addressCtrl.dispose();
    _phoneCtrl.dispose();
    _footerCtrl.dispose();
    super.dispose();
  }

  void _syncFromState(ShopSettings next) {
    if (_hasEdited) return;
    _nameCtrl.text = next.shopName;
    _addressCtrl.text = next.shopAddress;
    _phoneCtrl.text = next.shopPhone;
    _footerCtrl.text = next.receiptFooter;
    setState(() {
      _paperWidthMm = next.paperWidthMm;
      _autoPrint = next.autoPrintReceipt;
      _logoBase64 = next.logoBase64;
      _logoBytes = next.logoBytes;
    });
  }

  Future<void> _pickLogo() async {
    if (_isPickingLogo) return;
    setState(() => _isPickingLogo = true);
    try {
      final picker = ImagePicker();
      final picked = await picker.pickImage(
        source: ImageSource.gallery,
        maxWidth: 600,
        maxHeight: 600,
      );
      if (picked == null) return;

      final rawBytes = await picked.readAsBytes();
      final encoded = ShopSettings.encodeOptimizedLogo(rawBytes);
      if (encoded == null) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              backgroundColor: AppTheme.dangerFg,
              content: Text('තෝරපු image file එක කියවන්න බැරි වුණා.'),
            ),
          );
        }
        return;
      }

      if (mounted) {
        setState(() {
          _logoBase64 = encoded;
          _logoBytes = base64Decode(encoded);
          _hasEdited = true;
        });
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: AppTheme.dangerFg,
            content: Text('Logo තෝරන්න බැරි වුණා: $e'),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isPickingLogo = false);
    }
  }

  void _removeLogo() {
    setState(() {
      _logoBase64 = null;
      _logoBytes = null;
      _hasEdited = true;
    });
  }

  Future<void> _saveSettings() async {
    if (!_formKey.currentState!.validate() || _isSaving) return;

    setState(() => _isSaving = true);
    try {
      final updated = ShopSettings(
        shopName: _nameCtrl.text.trim(),
        shopAddress: _addressCtrl.text.trim(),
        shopPhone: _phoneCtrl.text.trim(),
        receiptFooter: _footerCtrl.text.trim(),
        paperWidthMm: _paperWidthMm,
        autoPrintReceipt: _autoPrint,
        logoBase64: _logoBase64,
      );
      await ref.read(shopSettingsProvider.notifier).save(updated);

      if (mounted) {
        setState(() => _hasEdited = false);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            backgroundColor: AppTheme.primaryGreen,
            content: Text('Shop settings save කරන ලදී!'),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: AppTheme.dangerFg,
            content: Text('Settings save කරන්න බැරි වුණා: $e'),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  Future<void> _runBackup({bool forceAll = false}) async {
    if (_isBackingUp || _isRestoring) return;
    setState(() => _isBackingUp = true);

    try {
      final summary =
          await ref.read(syncServiceProvider).syncAll(forceAll: forceAll);
      ref.invalidate(syncStatusProvider);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: AppTheme.primaryGreen,
            content: Text(
              summary.totalCount == 0
                  ? 'සියලුම දත්ත දැනටමත් Cloud එකේ Backup වෙලා තියෙනවා!'
                  : 'Cloud Backup සාර්ථකයි: ${summary.shortSummary}',
            ),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: AppTheme.dangerFg,
            content: Text('Backup failed: $e'),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isBackingUp = false);
    }
  }

  Future<void> _confirmAndRestore() async {
    if (_isBackingUp || _isRestoring) return;

    final mode = await showDialog<String>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Row(
          children: [
            Icon(Icons.cloud_download_rounded, color: AppTheme.primaryGreen),
            SizedBox(width: 10),
            Expanded(
              child: Text(
                'Restore from Cloud',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
              ),
            ),
          ],
        ),
        content: const SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'ඔබේ Cloud Backup එක මේ phone එකට download කරන්න ක්‍රමය තෝරන්න:',
                style: TextStyle(fontSize: 13.5, color: AppTheme.textPrimary),
              ),
              SizedBox(height: 12),
              Text(
                '• Merge (ආරක්ෂිතයි): දැනට phone එකේ ඇති data තියාගෙන Cloud data එකතු/update කරනවා.',
                style: TextStyle(fontSize: 12.5, color: AppTheme.textSecondary),
              ),
              SizedBox(height: 8),
              Text(
                '• Replace All (අලුත් phone එකකට): දැනට phone එකේ ඇති local data ඉවත් කරලා Cloud backup එක සම්පූර්ණයෙන් දානවා.',
                style: TextStyle(fontSize: 12.5, color: AppTheme.dangerFg),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          OutlinedButton(
            style: OutlinedButton.styleFrom(
              foregroundColor: AppTheme.dangerFg,
              side: const BorderSide(color: AppTheme.dangerFg),
            ),
            onPressed: () => Navigator.pop(context, 'replace'),
            child: const Text('Replace All'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, 'merge'),
            child: const Text('Merge'),
          ),
        ],
      ),
    );

    if (mode == null) return;

    setState(() => _isRestoring = true);
    try {
      final summary = await ref
          .read(syncServiceProvider)
          .restoreFromCloud(replaceLocal: mode == 'replace');
      ref.invalidate(syncStatusProvider);
      ref.invalidate(dailyReportProvider);

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: AppTheme.primaryGreen,
            content: Text(
              summary.totalCount == 0
                  ? 'Cloud එකේ restore කරන්න data හමුවුණේ නෑ.'
                  : 'Restore සාර්ථකයි: ${summary.shortSummary}',
            ),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: AppTheme.dangerFg,
            content: Text('Restore failed: $e'),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isRestoring = false);
    }
  }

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

  Future<void> _confirmSignOut() async {
    final pendingCount =
        ref.read(syncStatusProvider).value?.pendingCount ?? 0;
    final warningLine = pendingCount > 0
        ? 'දැනට Cloud Backup නොකළ items $pendingCountක් තියෙනවා.\n\n'
        : '';
    final confirm = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text(
          'Sign Out?',
          style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
        ),
        content: Text(
          '$warningLine'
          'ඔබ නැවත මේ account එකෙන්ම sign in වුණොත් phone එකේ තියෙන local data නැති වෙන්නේ නෑ.\n'
          'හැබැයි වෙනත් කඩේක email එකකින් log වුණොත් පරණ local data clear කරනවා.',
          style: const TextStyle(fontSize: 13.5, color: AppTheme.textSecondary),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: AppTheme.dangerFg,
            ),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Sign Out'),
          ),
        ],
      ),
    );

    if (confirm == true) {
      try {
        await ref.read(authServiceProvider).signOut();
        if (mounted) {
          Navigator.of(context).popUntil((route) => route.isFirst);
        }
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              backgroundColor: AppTheme.dangerFg,
              content: Text('Sign out failed: $e'),
            ),
          );
        }
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    ref.listen<ShopSettings>(shopSettingsProvider, (_, next) {
      _syncFromState(next);
    });

    final authUser = ref.watch(currentAuthUserProvider);
    final isOnline = ref.watch(isOnlineProvider);
    final syncStatusAsync = ref.watch(syncStatusProvider);
    final pinState = ref.watch(ownerPinProvider);
    final previewName = _nameCtrl.text.trim().isEmpty
        ? 'My Grocery Shop'
        : _nameCtrl.text.trim();
    final previewAddress = _addressCtrl.text.trim();
    final previewPhone = _phoneCtrl.text.trim();
    final previewFooter = _footerCtrl.text.trim();

    return Scaffold(
      appBar: AppBar(
        title: const Text('Shop Settings (කඩේ විස්තර)'),
        actions: const [
          OwnerLockActionButton(),
        ],
      ),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
          children: [
            // Account & Security Card
            if (authUser != null) ...[
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Row(
                    children: [
                      Container(
                        width: 44,
                        height: 44,
                        decoration: BoxDecoration(
                          color: AppTheme.primaryLight,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: const Icon(
                          Icons.verified_user_rounded,
                          color: AppTheme.primaryGreen,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'Shop Account',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: AppTheme.textSecondary,
                              ),
                            ),
                            Text(
                              authUser.email.isNotEmpty
                                  ? authUser.email
                                  : 'Signed In',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 14.5,
                                fontWeight: FontWeight.w700,
                                color: AppTheme.textPrimary,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      OutlinedButton.icon(
                        onPressed: _confirmSignOut,
                        style: OutlinedButton.styleFrom(
                          foregroundColor: AppTheme.dangerFg,
                          side: const BorderSide(color: AppTheme.dangerFg),
                          minimumSize: const Size(0, 38),
                          padding: const EdgeInsets.symmetric(horizontal: 12),
                        ),
                        icon: const Icon(Icons.logout_rounded, size: 16),
                        label: const Text('Sign Out'),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 14),
            ],

            // POS App PIN Auto-Lock Card
            _SettingsSectionCard(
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

            // Cloud Backup & Phone Restore Card
            _SettingsSectionCard(
              title: 'Cloud Backup & Phone Restore',
              subtitle: 'ඔබේ දත්ත Cloud එකේ ආරක්ෂා කරන්න හෝ අලුත් phone එකකට ගන්න',
              icon: Icons.cloud_sync_rounded,
              children: [
                syncStatusAsync.when(
                  loading: () => const LinearProgressIndicator(),
                  error: (_, _) => const SizedBox.shrink(),
                  data: (status) {
                    final dateFmt = DateFormat('MMM d, h:mm a');
                    final lastBackupText = status.lastBackupAt != null
                        ? dateFmt.format(status.lastBackupAt!)
                        : 'Never';
                    return Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: status.pendingCount > 0
                            ? AppTheme.warningBg
                            : AppTheme.primaryLight,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Wrap(
                            alignment: WrapAlignment.spaceBetween,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            spacing: 8,
                            runSpacing: 4,
                            children: [
                              Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    status.pendingCount > 0
                                        ? Icons.cloud_upload_outlined
                                        : Icons.cloud_done_rounded,
                                    size: 18,
                                    color: status.pendingCount > 0
                                        ? AppTheme.warningFg
                                        : AppTheme.primaryGreen,
                                  ),
                                  const SizedBox(width: 6),
                                  Text(
                                    status.pendingCount > 0
                                        ? '${status.pendingCount} items waiting to backup'
                                        : 'All data backed up',
                                    style: TextStyle(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w700,
                                      color: status.pendingCount > 0
                                          ? AppTheme.warningFg
                                          : AppTheme.primaryDark,
                                    ),
                                  ),
                                ],
                              ),
                              Text(
                                isOnline ? 'Online' : 'Offline',
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                  color: isOnline
                                      ? AppTheme.primaryGreen
                                      : AppTheme.dangerFg,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 6),
                          Text(
                            'Last Backup: $lastBackupText'
                            '${status.lastRestoreAt != null ? ' • Last Restore: ${dateFmt.format(status.lastRestoreAt!)}' : ''}',
                            style: const TextStyle(
                              fontSize: 11.5,
                              color: AppTheme.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    );
                  },
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: FilledButton.icon(
                        onPressed:
                            isOnline && !_isBackingUp && !_isRestoring
                                ? () => _runBackup()
                                : null,
                        icon: _isBackingUp
                            ? const SizedBox(
                                width: 16,
                                height: 16,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: Colors.white,
                                ),
                              )
                            : const Icon(Icons.cloud_upload_rounded, size: 18),
                        label: Text(_isBackingUp ? 'Backing up...' : 'Backup Now'),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed:
                            isOnline && !_isBackingUp && !_isRestoring
                                ? _confirmAndRestore
                                : null,
                        icon: _isRestoring
                            ? const SizedBox(
                                width: 16,
                                height: 16,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: AppTheme.primaryGreen,
                                ),
                              )
                            : const Icon(
                                Icons.cloud_download_rounded,
                                size: 18,
                                color: AppTheme.primaryGreen,
                              ),
                        label: Text(
                          _isRestoring ? 'Restoring...' : 'Restore',
                          style: const TextStyle(color: AppTheme.primaryGreen),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Align(
                  alignment: Alignment.centerRight,
                  child: TextButton.icon(
                    onPressed: isOnline && !_isBackingUp && !_isRestoring
                        ? () => _runBackup(forceAll: true)
                        : null,
                    icon: const Icon(Icons.sync_rounded, size: 16),
                    label: const Text(
                      'Force Full Backup (සියල්ල නැවත upload කරන්න)',
                      style: TextStyle(fontSize: 12),
                    ),
                  ),
                ),
              ],
            ),

            const SizedBox(height: 14),

            // Section 1: Shop Details
            _SettingsSectionCard(
              title: 'Shop Information',
              subtitle: 'බිල් පත්‍රයේ මුදුනේ print වන ඔබේ කඩේ විස්තර සහ Logo එක',
              icon: Icons.storefront_rounded,
              children: [
                // Shop Logo Picker Row
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: AppTheme.surfaceBg,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: AppTheme.borderSubtle),
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: 64,
                        height: 64,
                        clipBehavior: Clip.antiAlias,
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: AppTheme.borderSubtle),
                        ),
                        child: _logoBytes != null
                            ? Image.memory(
                                _logoBytes!,
                                fit: BoxFit.contain,
                              )
                            : const Icon(
                                Icons.add_photo_alternate_outlined,
                                size: 28,
                                color: AppTheme.textSecondary,
                              ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'Shop Logo (බිල් Logo එක)',
                              style: TextStyle(
                                fontSize: 13.5,
                                fontWeight: FontWeight.w700,
                                color: AppTheme.textPrimary,
                              ),
                            ),
                            const SizedBox(height: 2),
                            const Text(
                              'බිල් පත්‍රයේ උඩින්ම පෙන්වන logo එක තෝරන්න',
                              style: TextStyle(
                                fontSize: 11.5,
                                color: AppTheme.textSecondary,
                              ),
                            ),
                            const SizedBox(height: 8),
                            Wrap(
                              spacing: 8,
                              runSpacing: 6,
                              children: [
                                SizedBox(
                                  height: 34,
                                  child: FilledButton.tonalIcon(
                                    onPressed: _isPickingLogo ? null : _pickLogo,
                                    style: FilledButton.styleFrom(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 12,
                                      ),
                                      minimumSize: Size.zero,
                                      backgroundColor: AppTheme.primaryLight,
                                      foregroundColor: AppTheme.primaryDark,
                                    ),
                                    icon: _isPickingLogo
                                        ? const SizedBox(
                                            width: 14,
                                            height: 14,
                                            child: CircularProgressIndicator(
                                              strokeWidth: 2,
                                            ),
                                          )
                                        : const Icon(
                                            Icons.upload_rounded,
                                            size: 16,
                                          ),
                                    label: Text(
                                      _logoBytes != null
                                          ? 'Change Logo'
                                          : 'Choose Logo',
                                      style: const TextStyle(
                                        fontSize: 12.5,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ),
                                ),
                                if (_logoBytes != null)
                                  SizedBox(
                                    height: 34,
                                    child: OutlinedButton(
                                      onPressed: _removeLogo,
                                      style: OutlinedButton.styleFrom(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 10,
                                        ),
                                        minimumSize: Size.zero,
                                        foregroundColor: AppTheme.dangerFg,
                                        side: const BorderSide(
                                          color: AppTheme.dangerFg,
                                        ),
                                      ),
                                      child: const Text(
                                        'Remove',
                                        style: TextStyle(fontSize: 12),
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
                TextFormField(
                  controller: _nameCtrl,
                  textCapitalization: TextCapitalization.words,
                  decoration: const InputDecoration(
                    labelText: 'Shop Name (කඩේ නම)',
                    hintText: 'e.g., Perera Super Grocery',
                    prefixIcon: Icon(Icons.store_outlined),
                  ),
                  validator: (v) => (v == null || v.trim().isEmpty)
                      ? 'කඩේ නම ඇතුළත් කරන්න'
                      : null,
                  onChanged: (_) => setState(() => _hasEdited = true),
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _addressCtrl,
                  textCapitalization: TextCapitalization.words,
                  decoration: const InputDecoration(
                    labelText: 'Address (ලිපිනය)',
                    hintText: 'e.g., No. 45, Main Street, Galle',
                    prefixIcon: Icon(Icons.location_on_outlined),
                  ),
                  onChanged: (_) => setState(() => _hasEdited = true),
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _phoneCtrl,
                  keyboardType: TextInputType.phone,
                  decoration: const InputDecoration(
                    labelText: 'Phone Number (දුරකථන අංකය)',
                    hintText: 'e.g., 077 123 4567',
                    prefixIcon: Icon(Icons.phone_outlined),
                  ),
                  onChanged: (_) => setState(() => _hasEdited = true),
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _footerCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Receipt Footer Message (බිල් පහළ පණිවිඩය)',
                    hintText: 'e.g., Thank you! Come again.',
                    prefixIcon: Icon(Icons.short_text_rounded),
                  ),
                  onChanged: (_) => setState(() => _hasEdited = true),
                ),
              ],
            ),

            const SizedBox(height: 14),

            // Section 2: Receipt & Printer Settings
            _SettingsSectionCard(
              title: 'Receipt & Printer',
              subtitle: 'Thermal printer paper size සහ printing සැකසුම්',
              icon: Icons.print_rounded,
              children: [
                const Text(
                  'Thermal Paper Size',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: AppTheme.textSecondary,
                  ),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 10,
                  runSpacing: 8,
                  children: [
                    ChoiceChip(
                      label: const Text('58mm (Standard)'),
                      selected: _paperWidthMm == 58,
                      showCheckmark: false,
                      selectedColor: AppTheme.primaryGreen,
                      labelStyle: TextStyle(
                        fontWeight: FontWeight.w600,
                        color: _paperWidthMm == 58
                            ? Colors.white
                            : AppTheme.textPrimary,
                      ),
                      onSelected: (_) => setState(() {
                        _paperWidthMm = 58;
                        _hasEdited = true;
                      }),
                    ),
                    ChoiceChip(
                      label: const Text('80mm (Wide)'),
                      selected: _paperWidthMm == 80,
                      showCheckmark: false,
                      selectedColor: AppTheme.primaryGreen,
                      labelStyle: TextStyle(
                        fontWeight: FontWeight.w600,
                        color: _paperWidthMm == 80
                            ? Colors.white
                            : AppTheme.textPrimary,
                      ),
                      onSelected: (_) => setState(() {
                        _paperWidthMm = 80;
                        _hasEdited = true;
                      }),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text(
                    'Auto-Print on Checkout',
                    style: TextStyle(
                      fontSize: 14.5,
                      fontWeight: FontWeight.w600,
                      color: AppTheme.textPrimary,
                    ),
                  ),
                  subtitle: const Text(
                    'බිල් save කළ ගමන් printer එකට යවන්න',
                    style: TextStyle(
                      fontSize: 12,
                      color: AppTheme.textSecondary,
                    ),
                  ),
                  value: _autoPrint,
                  activeTrackColor: AppTheme.primaryGreen,
                  onChanged: (val) => setState(() {
                    _autoPrint = val;
                    _hasEdited = true;
                  }),
                ),
                const Divider(height: 20),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: Container(
                    width: 42,
                    height: 42,
                    decoration: BoxDecoration(
                      color: AppTheme.primaryLight,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Icon(
                      Icons.bluetooth_connected_rounded,
                      color: AppTheme.primaryGreen,
                    ),
                  ),
                  title: const Text(
                    'Bluetooth Printer Setup',
                    style: TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 14.5,
                    ),
                  ),
                  subtitle: const Text(
                    'Printer connect කිරීම සහ Test Print',
                    style: TextStyle(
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
                        builder: (_) => const PrinterSetupScreen(),
                      ),
                    );
                  },
                ),
              ],
            ),

            const SizedBox(height: 14),

            // Section 3: Live Receipt Preview
            _SettingsSectionCard(
              title: 'Live Receipt Preview',
              subtitle: 'ඔබේ බිල් පත්‍රය print වන ආකාරය ($_paperWidthMm mm)',
              icon: Icons.receipt_long_rounded,
              children: [
                Center(
                  child: Container(
                    width: _paperWidthMm == 80 ? 300 : 250,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 16,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xFFFCFBF7),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: AppTheme.borderSubtle),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.05),
                          blurRadius: 10,
                          offset: const Offset(0, 3),
                        ),
                      ],
                    ),
                    child: DefaultTextStyle(
                      style: const TextStyle(
                        fontFamily: 'monospace',
                        fontSize: 11,
                        color: Color(0xFF1F2937),
                        height: 1.4,
                      ),
                      child: Column(
                        children: [
                          if (_logoBytes != null) ...[
                            Image.memory(
                              _logoBytes!,
                              height: 56,
                              fit: BoxFit.contain,
                            ),
                            const SizedBox(height: 6),
                          ],
                          Text(
                            previewName,
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              fontSize: 14.5,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          if (previewAddress.isNotEmpty)
                            Text(
                              previewAddress,
                              textAlign: TextAlign.center,
                            ),
                          if (previewPhone.isNotEmpty)
                            Text(
                              'Tel: $previewPhone',
                              textAlign: TextAlign.center,
                            ),
                          const Padding(
                            padding: EdgeInsets.symmetric(vertical: 6),
                            child: Divider(
                              height: 1,
                              color: Color(0xFF9CA3AF),
                            ),
                          ),
                          const Row(
                            children: [
                              Expanded(
                                child: Text(
                                  'Samba Rice 1kg',
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                              SizedBox(width: 8),
                              Text('220.00'),
                            ],
                          ),
                          const Row(
                            children: [
                              Expanded(
                                child: Text(
                                  'Sugar 0.5kg',
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                              SizedBox(width: 8),
                              Text('135.00'),
                            ],
                          ),
                          const Padding(
                            padding: EdgeInsets.symmetric(vertical: 6),
                            child: Divider(
                              height: 1,
                              color: Color(0xFF9CA3AF),
                            ),
                          ),
                          const Row(
                            children: [
                              Expanded(
                                child: Text(
                                  'TOTAL',
                                  style: TextStyle(fontWeight: FontWeight.w800),
                                ),
                              ),
                              SizedBox(width: 8),
                              Text(
                                'Rs. 355.00',
                                style: TextStyle(fontWeight: FontWeight.w800),
                              ),
                            ],
                          ),
                          if (previewFooter.isNotEmpty) ...[
                            const SizedBox(height: 10),
                            Text(
                              previewFooter,
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),

            const SizedBox(height: 20),

            PrimaryButton(
              label: 'Save Settings',
              icon: Icons.save_rounded,
              isLoading: _isSaving,
              onPressed: _saveSettings,
            ),
          ],
        ),
      ),
    );
  }
}

class _SettingsSectionCard extends StatelessWidget {
  final String title;
  final String subtitle;
  final IconData icon;
  final List<Widget> children;

  const _SettingsSectionCard({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.children,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(icon, size: 20, color: AppTheme.primaryGreen),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: const TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                          color: AppTheme.textPrimary,
                        ),
                      ),
                      Text(
                        subtitle,
                        style: const TextStyle(
                          fontSize: 12,
                          color: AppTheme.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            ...children,
          ],
        ),
      ),
    );
  }
}
