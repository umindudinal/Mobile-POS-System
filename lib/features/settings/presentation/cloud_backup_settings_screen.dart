import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../../../core/network/connectivity_provider.dart';
import '../../../core/services/sync_service.dart';
import '../../../core/theme/app_theme.dart';
import '../../../shared/widgets/owner_lock_gate.dart';
import '../../reports/providers/reports_provider.dart';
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

  @override
  Widget build(BuildContext context) {
    final isOnline = ref.watch(isOnlineProvider);
    final syncStatusAsync = ref.watch(syncStatusProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Cloud Backup & Data'),
        actions: const [
          OwnerLockActionButton(),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
        children: [
          SettingsSectionCard(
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
                      label: Text(_isBackingUp ? 'Backing up...' : 'Backup Now'),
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
        ],
      ),
    );
  }
}
