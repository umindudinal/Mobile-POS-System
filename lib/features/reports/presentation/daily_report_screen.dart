import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/utils/currency_formatter.dart';
import '../providers/reports_provider.dart';

class DailyReportScreen extends ConsumerWidget {
  const DailyReportScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final reportAsync = ref.watch(dailyReportProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Daily Report'),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            tooltip: 'Refresh',
            onPressed: () => ref.invalidate(dailyReportProvider),
          ),
        ],
      ),
      body: reportAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text('Error: $e')),
        data: (report) {
          return RefreshIndicator(
            onRefresh: () async => ref.invalidate(dailyReportProvider),
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                GridView.count(
                  crossAxisCount: 2,
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  crossAxisSpacing: 12,
                  mainAxisSpacing: 12,
                  childAspectRatio: 1.4,
                  children: [
                    _StatCard(
                      title: 'Today\'s Sales',
                      value: CurrencyFormatter.format(report.totalSales),
                      icon: Icons.point_of_sale,
                      color: Colors.green,
                    ),
                    _StatCard(
                      title: 'Est. Profit',
                      value: CurrencyFormatter.format(report.totalProfit),
                      icon: Icons.trending_up,
                      color: Colors.blue,
                    ),
                    _StatCard(
                      title: 'Bills Count',
                      value: '${report.billCount}',
                      icon: Icons.receipt_long,
                      color: Colors.orange,
                    ),
                    _StatCard(
                      title: 'Total Credit Due',
                      value: CurrencyFormatter.format(report.totalCreditBalance),
                      icon: Icons.menu_book,
                      color: Colors.red,
                    ),
                  ],
                ),
                const SizedBox(height: 24),
                Text(
                  'Low Stock Alerts (${report.lowStockProducts.length})',
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                ),
                const SizedBox(height: 8),
                if (report.lowStockProducts.isEmpty)
                  const Card(
                    child: Padding(
                      padding: EdgeInsets.all(16),
                      child: Text('හැම භාණ්ඩයකම ප්‍රමාණවත් stock තියෙනවා.'),
                    ),
                  )
                else
                  ...report.lowStockProducts.map(
                    (p) => Card(
                      child: ListTile(
                        leading: const Icon(Icons.warning_amber_rounded, color: Colors.orange),
                        title: Text(p.name),
                        trailing: Text(
                          '${p.stockQty} ${p.unit}',
                          style: const TextStyle(
                            fontWeight: FontWeight.bold,
                            color: Colors.red,
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _StatCard extends StatelessWidget {
  final String title;
  final String value;
  final IconData icon;
  final Color color;

  const _StatCard({
    required this.title,
    required this.value,
    required this.icon,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, color: color, size: 28),
            const SizedBox(height: 6),
            Text(title, style: Theme.of(context).textTheme.bodySmall),
            const SizedBox(height: 4),
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                value,
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                  color: color,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}