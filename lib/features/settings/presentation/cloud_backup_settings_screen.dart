import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../../../core/l10n/app_language_provider.dart';
import '../../../core/network/connectivity_provider.dart';
import '../../../core/services/sync_service.dart';
import '../../../core/theme/app_theme.dart';
import '../../../shared/widgets/owner_lock_gate.dart';
import '../../reports/providers/reports_provider.dart';
import '../providers/staff_cashiers_provider.dart';
import 'widgets/receipt_preview_card.dart';

class CloudBackupSettingsScreen extends ConsumerStatefulWidget {
  const CloudBackupSettingsScreen({super.key});

  @override
  ConsumerState<CloudBackupSettingsScreen> createState() =>
      _CloudBackupSettingsScreenState();
}

class _CloudBackupSettingsScreenState
    extends ConsumerState<CloudBackupSettingsScreen> {
  bool _isBackingUp = false;
  bool _isRestoring = false;

  Future<void> _runBackup({bool forceAll = false}) async {
    if (_isBackingUp || _isRestoring) return;
    final s = ref.read(appStringsProvider);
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
                  ? s.t(
                      'All data is already backed up to Cloud!',
                      'සියලුම දත්ත දැනටමත් Cloud එකේ Backup වෙලා තියෙනවා!',
                    )
                  : s.t(
                      'Cloud backup completed: ${summary.shortSummary}',
                      'Cloud Backup සාර්ථකයි: ${summary.shortSummary}',
                    ),
            ),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: AppTheme.dangerFg,
            content: Text('${s.t('Backup failed', 'Backup අසාර්ථකයි')}: $e'),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isBackingUp = false);
    }
  }

  Future<void> _confirmAndRestore() async {
    if (_isBackingUp || _isRestoring) return;
    final s = ref.read(appStringsProvider);

    final mode = await showDialog<String>(
      context: context,
      builder: (_) => AlertDialog(
        title: Row(
          children: [
            const Icon(Icons.cloud_download_rounded,
                color: AppTheme.primaryGreen),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                s.t('Restore from Cloud', 'Cloud එකෙන් Restore කරන්න'),
                style:
                    const TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
              ),
            ),
          ],
        ),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                s.t(
                  'Choose how to download your Cloud Backup onto this device:',
                  'ඔබේ Cloud Backup එක මේ phone එකට download කරන්න ක්‍රමය තෝරන්න:',
                ),
                style:
                    const TextStyle(fontSize: 13.5, color: AppTheme.textPrimary),
              ),
              const SizedBox(height: 12),
              Text(
                s.t(
                  '• Merge (Safe): Keeps current device data and adds/updates records from Cloud.',
                  '• Merge (ආරක්ෂිතයි): දැනට phone එකේ ඇති data තියාගෙන Cloud data එකතු/update කරනවා.',
                ),
                style: const TextStyle(
                    fontSize: 12.5, color: AppTheme.textSecondary),
              ),
              const SizedBox(height: 8),
              Text(
                s.t(
                  '• Replace All (For a new device): Clears local device data and replaces everything with Cloud backup.',
                  '• Replace All (අලුත් phone එකකට): දැනට phone එකේ ඇති local data ඉවත් කරලා Cloud backup එක සම්පූර්ණයෙන් දානවා.',
                ),
                style:
                    const TextStyle(fontSize: 12.5, color: AppTheme.dangerFg),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(s.cancel),
          ),
          OutlinedButton(
            style: OutlinedButton.styleFrom(
              foregroundColor: AppTheme.dangerFg,
              side: const BorderSide(color: AppTheme.dangerFg),
            ),
            onPressed: () => Navigator.pop(context, 'replace'),
            child: Text(s.t('Replace All', 'සියල්ල Replace')),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, 'merge'),
            child: Text(s.t('Merge', 'Merge කරන්න')),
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
      await ref.read(staffCashiersProvider.notifier).reloadFromDatabase();
      ref.invalidate(syncStatusProvider);
      ref.invalidate(dailyReportProvider);

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: AppTheme.primaryGreen,
            content: Text(
              summary.totalCount == 0
                  ? s.t(
                      'No data found in Cloud to restore.',
                      'Cloud එකේ restore කරන්න data හමුවුණේ නෑ.',
                    )
                  : s.t(
                      'Restore completed: ${summary.shortSummary}',
                      'Restore සාර්ථකයි: ${summary.shortSummary}',
                    ),
            ),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: AppTheme.dangerFg,
            content: Text('${s.t('Restore failed', 'Restore අසාර්ථකයි')}: $e'),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isRestoring = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = ref.watch(appStringsProvider);
    final isOnline = ref.watch(isOnlineProvider);
    final syncStatusAsync = ref.watch(syncStatusProvider);

    return Scaffold(
      appBar: AppBar(
        title: Text(s.cloudBackupTitle),
        actions: const [
          OwnerLockActionButton(),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
        children: [
          SettingsSectionCard(
            title: s.t('Cloud Backup & Phone Restore', 'Cloud Backup & Phone Restore'),
            subtitle: s.t(
              'Protect your shop data in the Cloud or restore onto a new device',
              'ඔබේ දත්ත Cloud එකේ ආරක්ෂා කරන්න හෝ අලුත් phone එකකට ගන්න',
            ),
            icon: Icons.cloud_sync_rounded,
            children: [
              syncStatusAsync.when(
                loading: () => const LinearProgressIndicator(),
                error: (_, _) => const SizedBox.shrink(),
                data: (status) {
                  final dateFmt = DateFormat('MMM d, h:mm a');
                  final lastBackupText = status.lastBackupAt != null
                      ? dateFmt.format(status.lastBackupAt!)
                      : s.t('Never', 'තවම නෑ');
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
                                      ? s.t(
                                          '${status.pendingCount} items waiting to backup',
                                          'Backup කිරීමට items ${status.pendingCount}ක් ඇත',
                                        )
                                      : s.t(
                                          'All data backed up',
                                          'සියලුම දත්ත Backup වී ඇත',
                                        ),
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
                              isOnline ? s.online : s.offline,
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
                          '${s.t('Last Backup', 'අවසන් Backup')}: $lastBackupText'
                          '${status.lastRestoreAt != null ? ' • ${s.t('Last Restore', 'අවසන් Restore')}: ${dateFmt.format(status.lastRestoreAt!)}' : ''}',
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
                      onPressed: isOnline && !_isBackingUp && !_isRestoring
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
                      label: Text(
                        _isBackingUp
                            ? s.t('Backing up...', 'Backup වෙමින්...')
                            : s.t('Backup Now', 'දැන් Backup කරන්න'),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: isOnline && !_isBackingUp && !_isRestoring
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
                        _isRestoring
                            ? s.t('Restoring...', 'Restore වෙමින්...')
                            : s.t('Restore', 'Restore කරන්න'),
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
                  label: Text(
                    s.t(
                      'Force Full Backup (Re-upload all data)',
                      'Force Full Backup (සියල්ල නැවත upload කරන්න)',
                    ),
                    style: const TextStyle(fontSize: 12),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
