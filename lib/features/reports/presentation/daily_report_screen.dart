import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../../../core/l10n/app_language_provider.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/currency_formatter.dart';
import '../../../shared/widgets/empty_state.dart';
import '../../../shared/widgets/owner_lock_gate.dart';
import '../../products/presentation/add_edit_product_screen.dart';
import '../providers/reports_provider.dart';
import 'bill_history_screen.dart';

class DailyReportScreen extends ConsumerWidget {
  const DailyReportScreen({super.key});

  String _formatQty(double qty, String unit) {
    if (unit == 'pcs' || qty == qty.roundToDouble()) {
      return qty.toStringAsFixed(0);
    }
    return qty.toStringAsFixed(2);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(appStringsProvider);
    final reportAsync = ref.watch(dailyReportProvider);
    final todayLabel = DateFormat('EEEE, d MMM yyyy').format(DateTime.now());

    return Scaffold(
      appBar: AppBar(
        title: Text(s.t('Daily Report', 'දෛනික වාර්තාව')),
        actions: [
          const OwnerLockActionButton(),
          IconButton(
            icon: const Icon(Icons.receipt_long_rounded),
            tooltip: s.t('Bill History', 'පරණ බිල්'),
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const BillHistoryScreen()),
              );
            },
          ),
          IconButton(
            icon: const Icon(Icons.refresh_rounded),
            tooltip: s.t('Refresh', 'යාවත්කාලීන කරන්න'),
            onPressed: () => ref.invalidate(dailyReportProvider),
          ),
        ],
      ),
      body: reportAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => EmptyState(
          icon: Icons.error_outline_rounded,
          title: s.t('Could not load report', 'වාර්තාව load කරන්න බැරි වුණා'),
          subtitle: '$e',
          actionLabel: s.t('Retry', 'නැවත උත්සාහ කරන්න'),
          actionIcon: Icons.refresh_rounded,
          onAction: () => ref.invalidate(dailyReportProvider),
        ),
        data: (report) {
          final marginPct = report.totalSales > 0
              ? (report.totalProfit / report.totalSales) * 100
              : 0.0;

          return RefreshIndicator(
            onRefresh: () async => ref.invalidate(dailyReportProvider),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
              children: [
                // Hero Sales Card
                Container(
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      colors: [AppTheme.primaryDark, AppTheme.primaryGreen],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    borderRadius: BorderRadius.circular(20),
                    boxShadow: [
                      BoxShadow(
                        color: AppTheme.primaryGreen.withValues(alpha: 0.28),
                        blurRadius: 16,
                        offset: const Offset(0, 6),
                      ),
                    ],
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: Colors.white.withValues(alpha: 0.18),
                              borderRadius: BorderRadius.circular(20),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(
                                  Icons.calendar_today_rounded,
                                  size: 13,
                                  color: Colors.white,
                                ),
                                const SizedBox(width: 6),
                                Text(
                                  todayLabel,
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const Icon(
                            Icons.point_of_sale_rounded,
                            color: Colors.white70,
                            size: 24,
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      Text(
                        s.t("Today's Sales", 'අද මුළු විකුණුම්'),
                        style: const TextStyle(
                          color: Colors.white70,
                          fontSize: 13,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                      const SizedBox(height: 4),
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: Text(
                          CurrencyFormatter.format(report.totalSales),
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 30,
                            fontWeight: FontWeight.w800,
                            fontFeatures: [FontFeature.tabularFigures()],
                          ),
                        ),
                      ),
                      const SizedBox(height: 14),
                      Wrap(
                        spacing: 8,
                        runSpacing: 6,
                        children: [
                          _HeroMiniPill(
                            icon: Icons.receipt_long_rounded,
                            label: '${report.billCount} Bills',
                          ),
                          _HeroMiniPill(
                            icon: Icons.trending_up_rounded,
                            label: 'Margin ${marginPct.toStringAsFixed(1)}%',
                          ),
                        ],
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 14),

                // Secondary KPI Row
                Row(
                  children: [
                    Expanded(
                      child: _KpiCard(
                        title: s.t('Est. Profit', 'ඇස්තමේන්තු ලාභය'),
                        subtitle: s.t('Today', 'අද දින'),
                        value: CurrencyFormatter.format(report.totalProfit),
                        icon: Icons.trending_up_rounded,
                        fgColor: AppTheme.infoFg,
                        bgColor: AppTheme.infoBg,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: _KpiCard(
                        title: s.t('Credit Due', 'මුළු හිඟ ණය'),
                        subtitle: s.t('All Customers', 'සියලු Customers'),
                        value:
                            CurrencyFormatter.format(report.totalCreditBalance),
                        icon: Icons.menu_book_rounded,
                        fgColor: AppTheme.dangerFg,
                        bgColor: AppTheme.dangerBg,
                      ),
                    ),
                  ],
                ),

                const SizedBox(height: 14),

                // Bill History Quick Access Card
                Card(
                  clipBehavior: Clip.antiAlias,
                  child: InkWell(
                    onTap: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => const BillHistoryScreen(),
                        ),
                      );
                    },
                    child: Padding(
                      padding: const EdgeInsets.all(14),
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
                              Icons.receipt_long_rounded,
                              color: AppTheme.primaryGreen,
                              size: 22,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  s.t('Bill History', 'පරණ බිල් (Bill History)'),
                                  style: const TextStyle(
                                    fontSize: 15,
                                    fontWeight: FontWeight.w700,
                                    color: AppTheme.textPrimary,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  s.t(
                                    'Search past bills, view items, and reprint receipts',
                                    'පරණ බිල් search කරලා නැවත බලන්න සහ Reprint කරන්න',
                                  ),
                                  style: const TextStyle(
                                    fontSize: 12,
                                    color: AppTheme.textSecondary,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const Icon(
                            Icons.chevron_right_rounded,
                            color: AppTheme.textSecondary,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),

                const SizedBox(height: 22),

                // Low Stock Alerts Header
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Row(
                      children: [
                        const Icon(
                          Icons.warning_amber_rounded,
                          color: AppTheme.warningFg,
                          size: 20,
                        ),
                        const SizedBox(width: 8),
                        Text(
                          s.t('Low Stock Alerts', 'අඩු තොග අනතුරු ඇඟවීම්'),
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w800,
                            color: AppTheme.textPrimary,
                          ),
                        ),
                      ],
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: report.lowStockProducts.isEmpty
                            ? AppTheme.primaryLight
                            : AppTheme.warningBg,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text(
                        '${report.lowStockProducts.length} items',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: report.lowStockProducts.isEmpty
                              ? AppTheme.primaryGreen
                              : AppTheme.warningFg,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),

                if (report.lowStockProducts.isEmpty)
                  Card(
                    color: AppTheme.primaryLight,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                      side: BorderSide(
                        color: AppTheme.primaryGreen.withValues(alpha: 0.25),
                      ),
                    ),
                    child: const Padding(
                      padding: EdgeInsets.all(16),
                      child: Row(
                        children: [
                          Icon(
                            Icons.check_circle_rounded,
                            color: AppTheme.primaryGreen,
                            size: 26,
                          ),
                          SizedBox(width: 12),
                          Expanded(
                            child: Text(
                              'හැම භාණ්ඩයකම ප්‍රමාණවත් stock තියෙනවා.',
                              style: TextStyle(
                                fontWeight: FontWeight.w600,
                                color: AppTheme.primaryDark,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  )
                else
                  ...report.lowStockProducts.map((p) {
                    final isOut = p.stockQty <= 0;
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: Card(
                        clipBehavior: Clip.antiAlias,
                        child: ListTile(
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 6,
                          ),
                          leading: Container(
                            width: 42,
                            height: 42,
                            decoration: BoxDecoration(
                              color: isOut
                                  ? AppTheme.dangerBg
                                  : AppTheme.warningBg,
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Icon(
                              isOut
                                  ? Icons.remove_shopping_cart_rounded
                                  : Icons.warning_amber_rounded,
                              color: isOut
                                  ? AppTheme.dangerFg
                                  : AppTheme.warningFg,
                            ),
                          ),
                          title: Text(
                            p.name,
                            style: const TextStyle(
                              fontWeight: FontWeight.w700,
                              fontSize: 14.5,
                            ),
                          ),
                          subtitle: Text(
                            'Left: ${_formatQty(p.stockQty, p.unit)} ${p.unit} • Alert at ${_formatQty(p.lowStockAlert, p.unit)} ${p.unit}',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: isOut
                                  ? AppTheme.dangerFg
                                  : AppTheme.warningFg,
                            ),
                          ),
                          trailing: FilledButton.tonal(
                            onPressed: () {
                              Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (_) => AddEditProductScreen(
                                    existingProduct: p,
                                  ),
                                ),
                              );
                            },
                            style: FilledButton.styleFrom(
                              backgroundColor: AppTheme.primaryLight,
                              foregroundColor: AppTheme.primaryDark,
                              minimumSize: const Size(0, 36),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                              ),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(10),
                              ),
                            ),
                            child: const Text(
                              'Restock',
                              style: TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ),
                      ),
                    );
                  }),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _HeroMiniPill extends StatelessWidget {
  final IconData icon;
  final String label;

  const _HeroMiniPill({required this.icon, required this.label});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.16),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: Colors.white),
          const SizedBox(width: 6),
          Text(
            label,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 12,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}

class _KpiCard extends StatelessWidget {
  final String title;
  final String subtitle;
  final String value;
  final IconData icon;
  final Color fgColor;
  final Color bgColor;

  const _KpiCard({
    required this.title,
    required this.subtitle,
    required this.value,
    required this.icon,
    required this.fgColor,
    required this.bgColor,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                color: bgColor,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(icon, color: fgColor, size: 20),
            ),
            const SizedBox(height: 12),
            Text(
              title,
              style: const TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: AppTheme.textPrimary,
              ),
            ),
            Text(
              subtitle,
              style: const TextStyle(
                fontSize: 11,
                color: AppTheme.textSecondary,
              ),
            ),
            const SizedBox(height: 6),
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(
                value,
                style: TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w800,
                  color: fgColor,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
