import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/database/app_database.dart';
import '../../../core/database/database_provider.dart';
import '../../../core/database/sample_products_seeder.dart';
import '../../../core/l10n/app_language_provider.dart';
import '../../../core/services/sync_service.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/currency_formatter.dart';
import '../../../shared/widgets/empty_state.dart';
import '../../../shared/widgets/owner_lock_gate.dart';
import '../../../shared/widgets/pin_pad_dialog.dart';
import '../../billing/presentation/barcode_scanner_sheet.dart';
import '../../reports/providers/reports_provider.dart';
import '../../settings/providers/owner_pin_provider.dart';
import '../providers/categories_provider.dart';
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
  String? _selectedCategoryId;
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

  Future<void> _addCategory() async {
    final created = await CategoryActions.showAddCategoryDialog(context, ref);
    if (created != null && mounted) {
      setState(() => _selectedCategoryId = created.id);
    }
  }

  Future<void> _confirmDeleteCategory(Category category) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogCtx) => AlertDialog(
        title: const Text('Delete Category?'),
        content: Text(
          '"${category.name}" category එක delete කරන්නද? මේකෙ ඇති භාණ්ඩ delete වෙන්නේ නෑ (Uncategorized වෙයි).',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogCtx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppTheme.dangerFg),
            onPressed: () => Navigator.pop(dialogCtx, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    final db = ref.read(appDatabaseProvider);
    await CategoryActions.deleteCategory(db, category.id);
    ref.invalidate(syncStatusProvider);
    if (mounted && _selectedCategoryId == category.id) {
      setState(() => _selectedCategoryId = null);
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
    final s = ref.watch(appStringsProvider);
    final isCashierRestricted = ref.watch(ownerPinProvider).isCashierRestricted;
    final productsAsync = ref.watch(productsListProvider);
    final categories =
        ref.watch(categoriesListProvider).asData?.value ?? const <Category>[];
    final categoryNameById = {
      for (final c in categories) c.id: c.name,
    };
    final activeCategoryId = (_selectedCategoryId != null &&
            categoryNameById.containsKey(_selectedCategoryId))
        ? _selectedCategoryId
        : null;

    return Scaffold(
      appBar: AppBar(
        title: Text(s.t('Products', 'භාණ්ඩ')),
        actions: [
          const OwnerLockActionButton(),
          if (!isCashierRestricted)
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
                label: Text(s.t('Sample Items', 'නියැදි භාණ්ඩ')),
              ),
            ),
        ],
      ),
      floatingActionButton: isCashierRestricted
          ? null
          : FloatingActionButton.extended(
              heroTag: 'products_fab',
              onPressed: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => AddEditProductScreen(
                      initialCategoryId: activeCategoryId,
                    ),
                  ),
                );
              },
              icon: const Icon(Icons.add_rounded),
              label: Text(s.t('Add Product', 'භාණ්ඩයක් එකතු කරන්න')),
            ),
      body: productsAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => EmptyState(
          icon: Icons.error_outline_rounded,
          title: s.t('Could not load products', 'භාණ්ඩ load කරන්න බැරි වුණා'),
          subtitle: '$e',
        ),
        data: (products) {
          final lowStockCount = products
              .where((p) => p.stockQty > 0 && p.stockQty <= p.lowStockAlert)
              .length;
          final outOfStockCount =
              products.where((p) => p.stockQty <= 0).length;

          final filtered = products.where((p) {
            if (activeCategoryId != null && p.categoryId != activeCategoryId) {
              return false;
            }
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
              if (isCashierRestricted)
                Container(
                  width: double.infinity,
                  color: AppTheme.warningBg,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 8,
                  ),
                  child: Row(
                    children: [
                      const Icon(
                        Icons.badge_outlined,
                        size: 18,
                        color: AppTheme.warningFg,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          s.t(
                            'Cashier Mode — Price & stock view only. Cost & profit hidden.',
                            'Cashier Mode — මිල සහ තොග බැලීමට පමණයි. ගත්ත මිල සහ ලාභය සඟවා ඇත.',
                          ),
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: AppTheme.warningFg,
                          ),
                        ),
                      ),
                      const SizedBox(width: 6),
                      TextButton(
                        onPressed: () {
                          PinPadDialog.showVerify(
                            context,
                            ref,
                            title: s.t(
                              'Unlock Owner Mode',
                              'Owner Mode විවෘත කරන්න',
                            ),
                          );
                        },
                        style: TextButton.styleFrom(
                          foregroundColor: AppTheme.warningFg,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 4,
                          ),
                          minimumSize: Size.zero,
                          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        ),
                        child: Text(
                          s.t('Unlock', 'විවෘත කරන්න'),
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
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
                            label: s.t('Total', 'මුළු'),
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
                            label: s.t('Low Stock', 'අඩු තොග'),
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
                            label: s.t('Out of Stock', 'තොග අවසන්'),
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
                              hintText: s.t(
                                'Search by name or barcode...',
                                'නම හෝ Barcode වලින් සොයන්න...',
                              ),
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
                    const SizedBox(height: 10),
                    SizedBox(
                      height: 36,
                      child: ListView(
                        scrollDirection: Axis.horizontal,
                        children: [
                          ChoiceChip(
                            label: Text(s.t('All Categories', 'සියලු වර්ග')),
                            selected: activeCategoryId == null,
                            showCheckmark: false,
                            visualDensity: VisualDensity.compact,
                            selectedColor: AppTheme.primaryGreen,
                            labelStyle: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: activeCategoryId == null
                                  ? Colors.white
                                  : AppTheme.textPrimary,
                            ),
                            onSelected: (_) =>
                                setState(() => _selectedCategoryId = null),
                          ),
                          ...categories.map((cat) {
                            final selected = activeCategoryId == cat.id;
                            return Padding(
                              padding: const EdgeInsets.only(left: 6),
                              child: GestureDetector(
                                onLongPress: isCashierRestricted
                                    ? null
                                    : () => _confirmDeleteCategory(cat),
                                child: ChoiceChip(
                                  label: Text(cat.name),
                                  selected: selected,
                                  showCheckmark: false,
                                  visualDensity: VisualDensity.compact,
                                  selectedColor: AppTheme.primaryGreen,
                                  labelStyle: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                    color: selected
                                        ? Colors.white
                                        : AppTheme.textPrimary,
                                  ),
                                  onSelected: (_) => setState(
                                    () => _selectedCategoryId = cat.id,
                                  ),
                                ),
                              ),
                            );
                          }),
                          if (!isCashierRestricted)
                            Padding(
                              padding: const EdgeInsets.only(left: 6),
                              child: ActionChip(
                                avatar: const Icon(
                                  Icons.add_rounded,
                                  size: 16,
                                  color: AppTheme.primaryGreen,
                                ),
                                label: const Text(
                                  'Category',
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                    color: AppTheme.primaryGreen,
                                  ),
                                ),
                                visualDensity: VisualDensity.compact,
                                onPressed: _addCategory,
                              ),
                            ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const Divider(height: 1),
              Expanded(
                child: products.isEmpty
                    ? EmptyState(
                        icon: Icons.inventory_2_outlined,
                        title: s.t('No products yet', 'භාණ්ඩ කිසිවක් නෑ'),
                        subtitle: s.t(
                          'Add products in your shop to manage prices and stock.',
                          'ඔබේ කඩේ ඇති භාණ්ඩ එකතු කරලා stock සහ මිල කළමනාකරණය කරන්න.',
                        ),
                        actionLabel: s.t('Add Product', 'භාණ්ඩයක් එකතු කරන්න'),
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
                            title: s.t('No matching products', 'භාණ්ඩ හමුවුණේ නෑ'),
                            subtitle: s.t(
                              'Try another filter or search term.',
                              'වෙනත් filter එකක් හෝ search එකක් බලන්න.',
                            ),
                            actionLabel: s.t('Show All', 'සියල්ල පෙන්වන්න'),
                            actionIcon: Icons.refresh_rounded,
                            onAction: () {
                              _searchCtrl.clear();
                              setState(() {
                                _searchQuery = '';
                                _filter = _StockFilter.all;
                                _selectedCategoryId = null;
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
                                categoryName: p.categoryId != null
                                    ? categoryNameById[p.categoryId]
                                    : null,
                                formattedStock:
                                    '${_formatQty(p.stockQty, p.unit)} ${p.unit}',
                                showProfit: !isCashierRestricted,
                                onTap: () async {
                                  if (isCashierRestricted) {
                                    final unlocked =
                                        await PinPadDialog.showVerify(
                                      context,
                                      ref,
                                      title: s.t(
                                        'Owner PIN Required',
                                        'Owner PIN අවශ්‍යයි',
                                      ),
                                      subtitle: s.t(
                                        'Enter Owner PIN to edit "${p.name}" and view cost price',
                                        '"${p.name}" සංස්කරණය කිරීමට සහ ගත්ත මිල බැලීමට Owner PIN එක ඇතුළත් කරන්න',
                                      ),
                                    );
                                    if (!unlocked || !context.mounted) return;
                                  }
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
  final String? categoryName;
  final String formattedStock;
  final bool showProfit;
  final VoidCallback onTap;

  const _ProductListCard({
    required this.product,
    this.categoryName,
    required this.formattedStock,
    this.showProfit = true,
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
                        if (showProfit && product.costPrice > 0)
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
                    if (categoryName != null && categoryName!.isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 7,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: AppTheme.surfaceBg,
                          borderRadius: BorderRadius.circular(6),
                          border: Border.all(color: AppTheme.borderSubtle),
                        ),
                        child: Text(
                          categoryName!,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 10.5,
                            fontWeight: FontWeight.w600,
                            color: AppTheme.textSecondary,
                          ),
                        ),
                      ),
                    ],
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
                  Icon(
                    showProfit
                        ? Icons.chevron_right_rounded
                        : Icons.lock_outline_rounded,
                    size: showProfit ? 18 : 15,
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
