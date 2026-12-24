import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/database/app_database.dart';
import '../../../core/database/database_provider.dart';
import '../../../core/database/sample_products_seeder.dart';
import '../../../core/services/sync_service.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/currency_formatter.dart';
import '../../../shared/widgets/empty_state.dart';
import '../../../shared/widgets/owner_lock_gate.dart';
import '../../billing/presentation/barcode_scanner_sheet.dart';
import '../../reports/providers/reports_provider.dart';
import '../providers/product_list_provider.dart';
import 'add_edit_product_screen.dart';

enum _StockFilter { all, lowStock, outOfStock }

class ProductsScreen extends ConsumerStatefulWidget {
  const ProductsScreen({super.key});

  @override
  ConsumerState<ProductsScreen> createState() => _ProductsScreenState();
}

class _ProductsScreenState extends ConsumerState<ProductsScreen> {
  final _searchCtrl = TextEditingController();
  String _searchQuery = '';
  _StockFilter _filter = _StockFilter.all;
  bool _isSeeding = false;

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadSampleProducts() async {
    if (_isSeeding) return;
    setState(() => _isSeeding = true);
    try {
      final db = ref.read(appDatabaseProvider);
      final count = await SampleProductsSeeder.seed(db);
      ref.invalidate(dailyReportProvider);
      ref.invalidate(syncStatusProvider);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: AppTheme.primaryGreen,
            content: Text(
              count > 0
                  ? 'Sample භාණ්ඩ $count ක් Store එකට add කළා!'
                  : 'සියලුම Sample භාණ්ඩ දැනටමත් Store එකේ තියෙනවා.',
            ),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: AppTheme.dangerFg,
            content: Text('Sample products add කරන්න බැරි වුණා: $e'),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isSeeding = false);
    }
  }

  Future<void> _scanToSearch() async {
    final code = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => const BarcodeScannerSheet(),
    );
    if (code != null && code.isNotEmpty) {
      _searchCtrl.text = code;
      setState(() => _searchQuery = code.trim().toLowerCase());
    }
  }

  String _formatQty(double qty, String unit) {
    if (unit == 'pcs' || qty == qty.roundToDouble()) {
      return qty.toStringAsFixed(0);
    }
    return qty.toStringAsFixed(2);
  }

  @override
  Widget build(BuildContext context) {
    final productsAsync = ref.watch(productsListProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Products (භාණ්ඩ)'),
        actions: [
          const OwnerLockActionButton(),
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: TextButton.icon(
              onPressed: _isSeeding ? null : _loadSampleProducts,
              icon: _isSeeding
                  ? const SizedBox(
                      width: 14,
                      height: 14,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.auto_awesome_outlined, size: 18),
              label: const Text('Sample Items'),
            ),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        heroTag: 'products_fab',
        onPressed: () {
          Navigator.push(
            context,
            MaterialPageRoute(builder: (_) => const AddEditProductScreen()),
          );
        },
        icon: const Icon(Icons.add_rounded),
        label: const Text('Add Product'),
      ),
      body: productsAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => EmptyState(
          icon: Icons.error_outline_rounded,
          title: 'භාණ්ඩ load කරන්න බැරි වුණා',
          subtitle: '$e',
        ),
        data: (products) {
          final lowStockCount = products
              .where((p) => p.stockQty > 0 && p.stockQty <= p.lowStockAlert)
              .length;
          final outOfStockCount =
              products.where((p) => p.stockQty <= 0).length;

          final filtered = products.where((p) {
            if (_searchQuery.isNotEmpty) {
              final matchesName = p.name.toLowerCase().contains(_searchQuery);
              final matchesBarcode =
                  p.barcode?.toLowerCase().contains(_searchQuery) ?? false;
              if (!matchesName && !matchesBarcode) return false;
            }
            switch (_filter) {
              case _StockFilter.all:
                return true;
              case _StockFilter.lowStock:
                return p.stockQty > 0 && p.stockQty <= p.lowStockAlert;
              case _StockFilter.outOfStock:
                return p.stockQty <= 0;
            }
          }).toList();

          return Column(
            children: [
              Container(
                color: Colors.white,
                padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
                child: Column(
                  children: [
                    // Summary stat filter chips
                    Row(
                      children: [
                        Expanded(
                          child: _SummaryChip(
                            label: 'Total',
                            count: products.length,
                            color: AppTheme.primaryGreen,
                            bgColor: AppTheme.primaryLight,
                            selected: _filter == _StockFilter.all,
                            onTap: () =>
                                setState(() => _filter = _StockFilter.all),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: _SummaryChip(
                            label: 'Low Stock',
                            count: lowStockCount,
                            color: AppTheme.warningFg,
                            bgColor: AppTheme.warningBg,
                            selected: _filter == _StockFilter.lowStock,
                            onTap: () =>
                                setState(() => _filter = _StockFilter.lowStock),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: _SummaryChip(
                            label: 'Out of Stock',
                            count: outOfStockCount,
                            color: AppTheme.dangerFg,
                            bgColor: AppTheme.dangerBg,
                            selected: _filter == _StockFilter.outOfStock,
                            onTap: () => setState(
                              () => _filter = _StockFilter.outOfStock,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    // Search + Scan row
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: _searchCtrl,
                            decoration: InputDecoration(
                              hintText: 'නම හෝ Barcode වලින් සොයන්න...',
                              prefixIcon: const Icon(Icons.search_rounded),
                              suffixIcon: _searchQuery.isNotEmpty
                                  ? IconButton(
                                      icon: const Icon(Icons.close_rounded,
                                          size: 20),
                                      onPressed: () {
                                        _searchCtrl.clear();
                                        setState(() => _searchQuery = '');
                                      },
                                    )
                                  : null,
                            ),
                            onChanged: (val) => setState(
                              () => _searchQuery = val.trim().toLowerCase(),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        SizedBox(
                          height: 50,
                          width: 50,
                          child: OutlinedButton(
                            onPressed: _scanToSearch,
                            style: OutlinedButton.styleFrom(
                              padding: EdgeInsets.zero,
                              backgroundColor: Colors.white,
                            ),
                            child: const Icon(
                              Icons.qr_code_scanner_rounded,
                              color: AppTheme.primaryGreen,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const Divider(height: 1),
              Expanded(
                child: products.isEmpty
                    ? EmptyState(
                        icon: Icons.inventory_2_outlined,
                        title: 'භාණ්ඩ කිසිවක් නෑ',
                        subtitle:
                            'ඔබේ කඩේ ඇති භාණ්ඩ එකතු කරලා stock සහ මිල කළමනාකරණය කරන්න.',
                        actionLabel: 'Add Product',
                        actionIcon: Icons.add_rounded,
                        onAction: () {
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) => const AddEditProductScreen(),
                            ),
                          );
                        },
                      )
                    : filtered.isEmpty
                        ? EmptyState(
                            icon: Icons.filter_list_off_rounded,
                            title: 'භාණ්ඩ හමුවුණේ නෑ',
                            subtitle: 'වෙනත් filter එකක් හෝ search එකක් බලන්න.',
                            actionLabel: 'Show All',
                            actionIcon: Icons.refresh_rounded,
                            onAction: () {
                              _searchCtrl.clear();
                              setState(() {
                                _searchQuery = '';
                                _filter = _StockFilter.all;
                              });
                            },
                          )
                        : ListView.separated(
                            padding: const EdgeInsets.fromLTRB(12, 12, 12, 88),
                            itemCount: filtered.length,
                            separatorBuilder: (_, _) =>
                                const SizedBox(height: 10),
                            itemBuilder: (context, index) {
                              final p = filtered[index];
                              return _ProductListCard(
                                product: p,
                                formattedStock:
                                    '${_formatQty(p.stockQty, p.unit)} ${p.unit}',
                                onTap: () {
                                  Navigator.push(
                                    context,
                                    MaterialPageRoute(
                                      builder: (_) => AddEditProductScreen(
                                        existingProduct: p,
                                      ),
                                    ),
                                  );
                                },
                              );
                            },
                          ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _SummaryChip extends StatelessWidget {
  final String label;
  final int count;
  final Color color;
  final Color bgColor;
  final bool selected;
  final VoidCallback onTap;

  const _SummaryChip({
    required this.label,
    required this.count,
    required this.color,
    required this.bgColor,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
        decoration: BoxDecoration(
          color: selected ? bgColor : AppTheme.surfaceBg,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: selected ? color : AppTheme.borderSubtle,
            width: selected ? 1.6 : 1,
          ),
        ),
        child: Column(
          children: [
            Text(
              '$count',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w800,
                color: color,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
            const SizedBox(height: 2),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w600,
                color: selected ? color : AppTheme.textSecondary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ProductListCard extends StatelessWidget {
  final Product product;
  final String formattedStock;
  final VoidCallback onTap;

  const _ProductListCard({
    required this.product,
    required this.formattedStock,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final isOutOfStock = product.stockQty <= 0;
    final isLowStock =
        !isOutOfStock && product.stockQty <= product.lowStockAlert;
    final profit = product.sellingPrice - product.costPrice;

    final badgeBg = isOutOfStock
        ? AppTheme.dangerBg
        : isLowStock
            ? AppTheme.warningBg
            : AppTheme.primaryLight;
    final badgeFg = isOutOfStock
        ? AppTheme.dangerFg
        : isLowStock
            ? AppTheme.warningFg
            : AppTheme.primaryGreen;

    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            children: [
              Container(
                width: 46,
                height: 46,
                decoration: BoxDecoration(
                  color: badgeBg,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(
                  product.unit == 'pcs'
                      ? Icons.inventory_2_rounded
                      : Icons.scale_rounded,
                  color: badgeFg,
                  size: 22,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      product.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 15,
                        color: AppTheme.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Wrap(
                      spacing: 8,
                      runSpacing: 2,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Text(
                          '${CurrencyFormatter.format(product.sellingPrice)} / ${product.unit}',
                          style: const TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 13.5,
                            color: AppTheme.primaryGreen,
                            fontFeatures: [FontFeature.tabularFigures()],
                          ),
                        ),
                        if (product.costPrice > 0)
                          Text(
                            '• +${CurrencyFormatter.format(profit)}',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: profit >= 0
                                  ? AppTheme.infoFg
                                  : AppTheme.dangerFg,
                            ),
                          ),
                      ],
                    ),
                    if (product.barcode != null &&
                        product.barcode!.isNotEmpty) ...[
                      const SizedBox(height: 3),
                      Row(
                        children: [
                          const Icon(
                            Icons.qr_code_2_rounded,
                            size: 13,
                            color: AppTheme.textSecondary,
                          ),
                          const SizedBox(width: 4),
                          Expanded(
                            child: Text(
                              product.barcode!,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 11.5,
                                color: AppTheme.textSecondary,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: badgeBg,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(
                      isOutOfStock ? 'Out' : formattedStock,
                      style: TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 12.5,
                        color: badgeFg,
                      ),
                    ),
                  ),
                  const SizedBox(height: 6),
                  const Icon(
                    Icons.chevron_right_rounded,
                    size: 18,
                    color: AppTheme.textSecondary,
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
