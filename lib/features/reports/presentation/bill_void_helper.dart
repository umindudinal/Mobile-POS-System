import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/database/app_database.dart';
import '../../../core/database/database_provider.dart';
import '../../../core/l10n/app_language_provider.dart';
import '../../../core/services/sync_service.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/currency_formatter.dart';
import '../../../shared/widgets/pin_pad_dialog.dart';
import '../../settings/providers/owner_pin_provider.dart';
import '../providers/reports_provider.dart';

class BillVoidHelper {
  /// Runs the full Void / Refund flow for a completed [sale]:
  /// 1. Shows a clear confirmation dialog detailing stock & credit/cash restoration.
  /// 2. If Owner PIN is enabled, requires 4-digit Owner PIN verification.
  /// 3. Atomically voids the bill in Drift SQLite (restoring stock & credit).
  /// Returns `true` if the bill was voided.
  static Future<bool> confirmAndVoidSale(
    BuildContext context,
    WidgetRef ref, {
    required Sale sale,
    String? customerName,
  }) async {
    if (sale.status != 'completed') return false;

    final s = ref.read(appStringsProvider);
    final pinEnabled = ref.read(ownerPinProvider).isEnabled;
    final unpaidCredit =
        (sale.totalAmount - sale.paidAmount).clamp(0.0, double.infinity);
    final hasCreditRestore = sale.customerId != null && unpaidCredit > 0;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogCtx) => AlertDialog(
        title: Row(
          children: [
            const Icon(Icons.undo_rounded, color: AppTheme.dangerFg),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                s.t('Void / Refund Bill?', 'බිල අවලංගු (Void / Refund) කරන්නද?'),
                style:
                    const TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
              ),
            ),
          ],
        ),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: AppTheme.dangerBg,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      sale.billNumber,
                      style: const TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w800,
                        color: AppTheme.dangerFg,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      CurrencyFormatter.format(sale.totalAmount),
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                        color: AppTheme.dangerFg,
                        fontFeatures: [FontFeature.tabularFigures()],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              Text(
                s.t(
                  'Voiding this bill will automatically:',
                  'මේ බිල අවලංගු කළ විට ස්වයංක්‍රීයව සිදුවන දේ:',
                ),
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: AppTheme.textPrimary,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                s.t(
                  '• Return all sold item quantities back to product stock',
                  '• විකුණූ සියලුම භාණ්ඩ ප්‍රමාණ නැවත Stock එකට එකතු වේ',
                ),
                style: const TextStyle(
                  fontSize: 12.5,
                  color: AppTheme.textSecondary,
                ),
              ),
              const SizedBox(height: 4),
              if (hasCreditRestore)
                Text(
                  s.t(
                    '• Reduce ${customerName ?? "customer"}\'s credit balance by ${CurrencyFormatter.format(unpaidCredit)}',
                    '• ${customerName ?? "Customer"} ගේ ණය ශේෂයෙන් ${CurrencyFormatter.format(unpaidCredit)} අඩු වේ',
                  ),
                  style: const TextStyle(
                    fontSize: 12.5,
                    color: AppTheme.textSecondary,
                  ),
                )
              else
                Text(
                  s.t(
                    '• Remove ${CurrencyFormatter.format(sale.totalAmount)} from sales & profit reports',
                    '• දෛනික විකුණුම් සහ ලාභ වාර්තා වලින් ${CurrencyFormatter.format(sale.totalAmount)} ඉවත් වේ',
                  ),
                  style: const TextStyle(
                    fontSize: 12.5,
                    color: AppTheme.textSecondary,
                  ),
                ),
              if (pinEnabled) ...[
                const SizedBox(height: 10),
                Row(
                  children: [
                    const Icon(
                      Icons.lock_outline_rounded,
                      size: 15,
                      color: AppTheme.primaryGreen,
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        s.t(
                          'Owner PIN verification required on the next step.',
                          'ඊළඟ පියවරේදී Owner PIN එක තහවුරු කළ යුතුය.',
                        ),
                        style: const TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w600,
                          color: AppTheme.primaryDark,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogCtx, false),
            child: Text(s.cancel),
          ),
          FilledButton.icon(
            style: FilledButton.styleFrom(backgroundColor: AppTheme.dangerFg),
            onPressed: () => Navigator.pop(dialogCtx, true),
            icon: const Icon(Icons.undo_rounded, size: 17),
            label: Text(s.t('Void / Refund', 'අවලංගු කරන්න')),
          ),
        ],
      ),
    );

    if (confirmed != true || !context.mounted) return false;

    // Require Owner PIN when enabled
    if (pinEnabled) {
      final verified = await PinPadDialog.showVerify(
        context,
        ref,
        title: s.t('Owner PIN Required', 'Owner PIN අවශ්‍යයි'),
        subtitle: s.t(
          'Enter 4-digit Owner PIN to void bill ${sale.billNumber}',
          '${sale.billNumber} බිල අවලංගු කිරීමට Owner PIN එක ඇතුළත් කරන්න',
        ),
        unlockSession: false,
      );
      if (!verified || !context.mounted) return false;
    }

    try {
      final db = ref.read(appDatabaseProvider);
      final voided = await db.salesDao.voidSale(sale.id);
      if (!voided) return false;

      ref.invalidate(dailyReportProvider);
      ref.invalidate(syncStatusProvider);

      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: AppTheme.primaryGreen,
            content: Text(
              hasCreditRestore
                  ? s.t(
                      'Bill voided! Stock & customer credit balance restored.',
                      'බිල අවලංගු කළා! Stock සහ ණය ශේෂය නැවත සකසන ලදී.',
                    )
                  : s.t(
                      'Bill voided & refunded! Product stock restored.',
                      'බිල අවලංගු කළා! භාණ්ඩ Stock නැවත එකතු කරන ලදී.',
                    ),
            ),
          ),
        );
      }
      return true;
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: AppTheme.dangerFg,
            content: Text('${s.t('Could not void bill', 'බිල අවලංගු කළ නොහැක')}: $e'),
          ),
        );
      }
      return false;
    }
  }
}
