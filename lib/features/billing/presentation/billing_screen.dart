import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/database/app_database.dart';
import '../../../core/database/database_provider.dart';
import '../../../core/database/sample_products_seeder.dart';
import '../../../core/l10n/app_language_provider.dart';
import '../../../core/network/connectivity_provider.dart';
import '../../../core/services/printer_service.dart';
import '../../../core/services/receipt_builder.dart';
import '../../../core/services/sync_service.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/currency_formatter.dart';
import '../../../core/utils/scale_barcode_parser.dart';
import '../../../shared/widgets/empty_state.dart';
import '../../../shared/widgets/offline_banner.dart';
import '../../../shared/widgets/owner_lock_gate.dart';
import '../../../shared/widgets/pin_pad_dialog.dart';
import '../../credit_ledger/presentation/customers_screen.dart';
import '../../credit_ledger/providers/credit_provider.dart';
import '../../products/presentation/add_edit_product_screen.dart';
import '../../products/providers/categories_provider.dart';
import '../../products/providers/product_list_provider.dart';
import '../../reports/providers/reports_provider.dart';
import '../../settings/presentation/printer_setup_screen.dart';
import '../../settings/presentation/settings_screen.dart';
import '../../settings/providers/owner_pin_provider.dart';
import '../../settings/providers/shop_settings_provider.dart';
import '../../settings/providers/staff_cashiers_provider.dart';
import '../providers/cart_provider.dart';
import '../providers/checkout_provider.dart';
import '../providers/held_bills_provider.dart';
import 'barcode_scanner_sheet.dart';
import 'widgets/bill_receipt_dialog.dart';
import 'widgets/held_bills_sheet.dart';
import 'widgets/weight_input_dialog.dart';

enum _BillingFilter { all, inStock, lowStock, weighted }

class BillingScreen extends ConsumerStatefulWidget {
  const BillingScreen({super.key});

  @override
  ConsumerState<BillingScreen> createState() => _BillingScreenState();
}

class _BillingScreenState extends ConsumerState<BillingScreen> {
  final _searchCtrl = TextEditingController();
  String _searchQuery = '';
  _BillingFilter _filter = _BillingFilter.all;
  String? _selectedCategoryId;
  bool _isSyncing = false;
  bool _isSeeding = false;

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadSampleProducts() async {
    if (_isSeeding) return;
    if (ref.read(ownerPinProvider).isCashierRestricted) {
      final unlocked = await PinPadDialog.showVerify(
        context,
        ref,
        title: ref.read(appStringsProvider).t(
              'Owner PIN Required',
              'Owner PIN අවශ්‍යයි',
            ),
      );
      if (!unlocked || !mounted) return;
    }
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

  Future<void> _syncNow() async {
    if (_isSyncing) return;
    setState(() => _isSyncing = true);

    try {
      final summary = await ref.read(syncServiceProvider).syncAll();
      ref.invalidate(syncStatusProvider);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              summary.totalCount == 0
                  ? 'All data is already backed up!'
                  : 'Backup completed: ${summary.shortSummary}',
            ),
            backgroundColor: AppTheme.primaryGreen,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Sync failed: $e'),
            backgroundColor: AppTheme.dangerFg,
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isSyncing = false);
      }
    }
  }

  Future<void> _scanBarcode() async {
    final code = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => const BarcodeScannerSheet(),
    );

    if (code == null || code.isEmpty) return;
    await _handleScannedBarcode(code);
  }

  /// Resolves either a standard product barcode or an EAN-13 weight-embedded
  /// weighing scale barcode (`[20-29][5-digit PLU][5-digit grams][check]`).
  Future<bool> _handleScannedBarcode(
    String rawCode, {
    bool showNotFoundMessage = true,
  }) async {
    final code = rawCode.trim();
    if (code.isEmpty) return false;

    final db = ref.read(appDatabaseProvider);

    // 1. Try exact barcode / PLU match first
    final exactProduct = await db.productsDao.getByBarcode(code);
    if (!mounted) return false;
    if (exactProduct != null) {
      await _onProductTap(exactProduct);
      return true;
    }

    // 2. Try Supermarket Scale Weight-Embedded EAN-13 barcode (prefix 20-29)
    final scale = ScaleBarcodeParser.parse(code);
    if (scale != null) {
      Product? matched = await db.productsDao.getByBarcode(scale.pluCode);
      matched ??= await db.productsDao.getByBarcode(scale.pluCodeTrimmed);

      if (!mounted) return false;
      if (matched != null) {
        final decodedQty = scale.quantityForUnit(matched.unit);
        _addProductDirectWithQty(matched, decodedQty);
        return true;
      }

      if (showNotFoundMessage) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: AppTheme.warningFg,
            content: Text(
              'Scale PLU ${scale.pluCode} (${scale.grams}g) සඳහා භාණ්ඩයක් හමුවුණේ නෑ.',
            ),
          ),
        );
      }
      return false;
    }

    if (showNotFoundMessage) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Barcode එකට ගැලපෙන භාණ්ඩයක් නෑ: $code'),
          action: SnackBarAction(
            label: 'Add New',
            textColor: Colors.amberAccent,
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => AddEditProductScreen(initialBarcode: code),
                ),
              );
            },
          ),
        ),
      );
    }
    return false;
  }

  void _addProductDirectWithQty(Product product, double qty) {
    if (product.stockQty <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: AppTheme.dangerFg,
          content: Text('${product.name} stock ඉවරයි (Out of Stock)!'),
        ),
      );
      return;
    }

    final added = ref.read(cartProvider.notifier).addItem(
          productId: product.id,
          name: product.name,
          unit: product.unit,
          unitPrice: product.sellingPrice,
          costPrice: product.costPrice,
          maxStock: product.stockQty,
          qty: qty,
        );

    if (!added) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: AppTheme.warningFg,
          content: Text(
            '${product.name} උපරිම stock (${_formatQty(product.stockQty, product.unit)} ${product.unit}) ඉක්මවිය නොහැක.',
          ),
        ),
      );
      return;
    }

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        backgroundColor: AppTheme.primaryGreen,
        duration: const Duration(seconds: 2),
        content: Text(
          'Added: ${product.name} (${_formatQty(qty, product.unit)} ${product.unit}) • ${CurrencyFormatter.format(qty * product.sellingPrice)}',
        ),
      ),
    );
  }

  Future<void> _onProductTap(Product product) async {
    if (product.stockQty <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: AppTheme.dangerFg,
          content: Text('${product.name} stock ඉවරයි (Out of Stock)!'),
        ),
      );
      return;
    }

    final inCart = ref.read(cartProvider).qtyForProduct(product.id);
    final remaining = product.stockQty - inCart;

    if (remaining <= 1e-9) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: AppTheme.warningFg,
          content: Text(
            '${product.name} උපරිම stock ප්‍රමාණය (${_formatQty(product.stockQty, product.unit)} ${product.unit}) දැනටමත් Cart එකේ තියෙනවා.',
          ),
        ),
      );
      return;
    }

    double qty = 1.0;

    if (product.unit != 'pcs') {
      final result = await showDialog<double>(
        context: context,
        builder: (_) => WeightInputDialog(
          productName: product.name,
          unit: product.unit,
          unitPrice: product.sellingPrice,
          maxQty: remaining,
          isSinhala: ref.read(appLanguageProvider) == AppLanguage.si,
        ),
      );
      if (result == null || result <= 0) return;
      qty = result;
    } else if (remaining < 1.0 - 1e-9) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: AppTheme.warningFg,
          content: Text(
            '${product.name} ඉතිරි stock ප්‍රමාණය ප්‍රමාණවත් නෑ.',
          ),
        ),
      );
      return;
    }

    final added = ref.read(cartProvider.notifier).addItem(
          productId: product.id,
          name: product.name,
          unit: product.unit,
          unitPrice: product.sellingPrice,
          costPrice: product.costPrice,
          maxStock: product.stockQty,
          qty: qty,
        );

    if (!added && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: AppTheme.warningFg,
          content: Text(
            '${product.name} උපරිම stock (${_formatQty(product.stockQty, product.unit)} ${product.unit}) ඉක්මවිය නොහැක.',
          ),
        ),
      );
    }
  }

  Future<void> _showCartSheet() async {
    final completed = await showModalBottomSheet<_CompletedBillData>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => const _CartSheet(),
    );

    if (completed == null || !mounted) return;

    await showDialog<void>(
      context: context,
      builder: (_) => BillReceiptDialog(
        shopSettings: completed.shopSettings,
        billNumber: completed.billNumber,
        createdAt: completed.createdAt,
        items: completed.items,
        subtotal: completed.subtotal,
        discount: completed.discount,
        totalAmount: completed.totalAmount,
        paidAmount: completed.paidAmount,
        paymentMethod: completed.paymentMethod,
        customerName: completed.customerName,
        customerPhone: completed.customerPhone,
        cashierName: completed.cashierName,
        isSinhala: ref.read(appStringsProvider).isSi,
        printed: completed.printed,
      ),
    );
  }

  String _formatQty(double qty, String unit) {
    if (unit == 'pcs' || qty == qty.roundToDouble()) {
      return qty.toStringAsFixed(0);
    }
    return qty.toStringAsFixed(2);
  }

  Future<void> _showHeldBillsSheet() async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => HeldBillsBottomSheet(
        onResumed: _showCartSheet,
      ),
    );
  }

  Future<void> _holdCurrentCartFromBar() async {
    final s = ref.read(appStringsProvider);
    final held = await showHoldBillDialog(context, ref);
    if (held != null && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: AppTheme.warningFg,
          content: Text(
            s.t(
              'Held "${held.label}" — ready for next customer!',
              '"${held.label}" තාවකාලිකව තැබුවා — ඊළඟ බිල දාන්න!',
            ),
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = ref.watch(appStringsProvider);
    final productsAsync = ref.watch(productsListProvider);
    final cart = ref.watch(cartProvider);
    final heldBills = ref.watch(heldBillsProvider);
    final isOnline = ref.watch(isOnlineProvider);
    final shopSettings = ref.watch(shopSettingsProvider);
    final pendingSyncCount = ref.watch(syncStatusProvider).maybeWhen(
          data: (s) => s.pendingCount,
          orElse: () => 0,
        );

    final cartQtyById = <String, double>{
      for (final item in cart.items) item.productId: item.qty,
    };

    return Scaffold(
      appBar: AppBar(
        title: Row(
          children: [
            Container(
              width: 34,
              height: 34,
              clipBehavior: Clip.antiAlias,
              decoration: BoxDecoration(
                color: AppTheme.primaryLight,
                borderRadius: BorderRadius.circular(10),
              ),
              child: shopSettings.logoBytes != null
                  ? Image.memory(
                      shopSettings.logoBytes!,
                      fit: BoxFit.cover,
                    )
                  : const Icon(
                      Icons.storefront_rounded,
                      color: AppTheme.primaryGreen,
                      size: 20,
                    ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                shopSettings.shopName,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 10),
            child: InkWell(
              onTap: isOnline && !_isSyncing ? _syncNow : null,
              borderRadius: BorderRadius.circular(20),
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: isOnline ? AppTheme.primaryLight : AppTheme.dangerBg,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (_isSyncing)
                      const SizedBox(
                        width: 14,
                        height: 14,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: AppTheme.primaryGreen,
                        ),
                      )
                    else
                      Icon(
                        isOnline
                            ? Icons.cloud_done_rounded
                            : Icons.cloud_off_rounded,
                        size: 16,
                        color: isOnline
                            ? AppTheme.primaryGreen
                            : AppTheme.dangerFg,
                      ),
                    const SizedBox(width: 5),
                    Text(
                      _isSyncing
                          ? 'Syncing'
                          : isOnline
                              ? (pendingSyncCount > 0
                                  ? 'Sync ($pendingSyncCount)'
                                  : 'Synced')
                              : 'Offline',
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
              ),
            ),
          ),
          const SizedBox(width: 4),
          IconButton(
            icon: const Icon(Icons.print_rounded),
            tooltip: 'Bluetooth Printer',
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const PrinterSetupScreen()),
              );
            },
          ),
          const OwnerLockActionButton(),
          IconButton(
            icon: const Icon(Icons.settings_outlined),
            tooltip: 'Shop Settings',
            onPressed: () {
              ref.invalidate(syncStatusProvider);
              Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const SettingsScreen()),
              );
            },
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: Column(
        children: [
          if (!isOnline) const OfflineBanner(),
          // Search & Scan bar
          Container(
            color: Colors.white,
            padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
            child: Column(
              children: [
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _searchCtrl,
                        decoration: InputDecoration(
                          hintText: s.t(
                            'Search product or barcode...',
                            'භාණ්ඩය හෝ Barcode සොයන්න...',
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
                        onSubmitted: (val) async {
                          final trimmed = val.trim();
                          if (trimmed.isEmpty) return;
                          final handled = await _handleScannedBarcode(
                            trimmed,
                            showNotFoundMessage: false,
                          );
                          if (handled && mounted) {
                            _searchCtrl.clear();
                            setState(() => _searchQuery = '');
                          }
                        },
                      ),
                    ),
                    const SizedBox(width: 10),
                    SizedBox(
                      height: 50,
                      width: 54,
                      child: FilledButton(
                        onPressed: _scanBarcode,
                        style: FilledButton.styleFrom(
                          padding: EdgeInsets.zero,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ),
                        child: const Icon(Icons.qr_code_scanner_rounded,
                            size: 24),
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
                      _FilterPill(
                        label: s.t('All', 'සියල්ල'),
                        selected: _filter == _BillingFilter.all,
                        onTap: () =>
                            setState(() => _filter = _BillingFilter.all),
                      ),
                      const SizedBox(width: 8),
                      _FilterPill(
                        label: s.t('In Stock', 'තොග ඇති'),
                        selected: _filter == _BillingFilter.inStock,
                        onTap: () =>
                            setState(() => _filter = _BillingFilter.inStock),
                      ),
                      const SizedBox(width: 8),
                      _FilterPill(
                        label: s.t('Low Stock', 'අඩු තොග'),
                        selected: _filter == _BillingFilter.lowStock,
                        onTap: () =>
                            setState(() => _filter = _BillingFilter.lowStock),
                      ),
                      const SizedBox(width: 8),
                      _FilterPill(
                        label: s.t('Weight (kg/g/l)', 'බර (kg/g/l)'),
                        selected: _filter == _BillingFilter.weighted,
                        onTap: () =>
                            setState(() => _filter = _BillingFilter.weighted),
                      ),
                    ],
                  ),
                ),
                Builder(
                  builder: (context) {
                    final categories = ref
                            .watch(categoriesListProvider)
                            .asData
                            ?.value ??
                        const <Category>[];
                    if (categories.isEmpty) return const SizedBox.shrink();
                    final activeCatId = (_selectedCategoryId != null &&
                            categories.any((c) => c.id == _selectedCategoryId))
                        ? _selectedCategoryId
                        : null;
                    return Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: SizedBox(
                        height: 34,
                        child: ListView(
                          scrollDirection: Axis.horizontal,
                          children: [
                            _FilterPill(
                              label: s.t('All Categories', 'සියලු වර්ග'),
                              selected: activeCatId == null,
                              onTap: () =>
                                  setState(() => _selectedCategoryId = null),
                            ),
                            ...categories.map((cat) {
                              return Padding(
                                padding: const EdgeInsets.only(left: 8),
                                child: _FilterPill(
                                  label: cat.name,
                                  selected: activeCatId == cat.id,
                                  onTap: () => setState(
                                    () => _selectedCategoryId = cat.id,
                                  ),
                                ),
                              );
                            }),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ],
            ),
          ),
          const Divider(height: 1),
          // Held / Parked Bills Banner (when 1+ bills are parked)
          if (heldBills.isNotEmpty)
            Material(
              color: AppTheme.warningBg,
              child: InkWell(
                onTap: _showHeldBillsSheet,
                child: Container(
                  width: double.infinity,
                  padding:
                      const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
                  decoration: const BoxDecoration(
                    border: Border(
                      bottom: BorderSide(color: Color(0xFFFDE68A)),
                    ),
                  ),
                  child: Row(
                    children: [
                      const Icon(
                        Icons.pause_circle_filled_rounded,
                        size: 19,
                        color: AppTheme.warningFg,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          s.t(
                            '${heldBills.length} Held ${heldBills.length == 1 ? 'Bill' : 'Bills'} • Tap to resume',
                            'තාවකාලිකව තැබූ බිල් ${heldBills.length}ක් ඇත • Resume කිරීමට tap කරන්න',
                          ),
                          style: const TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700,
                            color: AppTheme.warningFg,
                          ),
                        ),
                      ),
                      Text(
                        CurrencyFormatter.format(
                          heldBills.fold(
                            0.0,
                            (sum, b) => sum + b.totalAmount,
                          ),
                        ),
                        style: const TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w800,
                          color: AppTheme.warningFg,
                          fontFeatures: [FontFeature.tabularFigures()],
                        ),
                      ),
                      const SizedBox(width: 4),
                      const Icon(
                        Icons.chevron_right_rounded,
                        size: 18,
                        color: AppTheme.warningFg,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          // Products Grid
          Expanded(
            child: productsAsync.when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (e, _) => EmptyState(
                icon: Icons.error_outline_rounded,
                title: 'දත්ත load කරන්න බැරි වුණා',
                subtitle: '$e',
              ),
              data: (products) {
                final categories = ref
                        .watch(categoriesListProvider)
                        .asData
                        ?.value ??
                    const <Category>[];
                final activeCatId = (_selectedCategoryId != null &&
                        categories.any((c) => c.id == _selectedCategoryId))
                    ? _selectedCategoryId
                    : null;

                final filtered = products.where((p) {
                  if (activeCatId != null && p.categoryId != activeCatId) {
                    return false;
                  }
                  if (_searchQuery.isNotEmpty) {
                    final matchesName =
                        p.name.toLowerCase().contains(_searchQuery);
                    final matchesBarcode =
                        p.barcode?.toLowerCase().contains(_searchQuery) ??
                            false;
                    if (!matchesName && !matchesBarcode) return false;
                  }
                  switch (_filter) {
                    case _BillingFilter.all:
                      return true;
                    case _BillingFilter.inStock:
                      return p.stockQty > 0;
                    case _BillingFilter.lowStock:
                      return p.stockQty <= p.lowStockAlert;
                    case _BillingFilter.weighted:
                      return p.unit != 'pcs';
                  }
                }).toList();

                if (products.isEmpty) {
                  return EmptyState(
                    icon: Icons.inventory_2_outlined,
                    title: s.t('No products added yet', 'තවම භාණ්ඩ එකතු කරලා නෑ'),
                    subtitle: s.t(
                      'Add your shop products first to start billing.',
                      'බිල් දාන්න පටන් ගන්න මුලින්ම ඔබේ කඩේ භාණ්ඩ එකතු කරන්න.',
                    ),
                    actionLabel: s.t('Add First Product', 'පළමු භාණ්ඩය එකතු කරන්න'),
                    actionIcon: Icons.add_rounded,
                    onAction: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => const AddEditProductScreen(),
                        ),
                      );
                    },
                    secondaryActionLabel: _isSeeding
                        ? s.t('Loading Sample Items...', 'නියැදි භාණ්ඩ එකතු වෙමින්...')
                        : s.t('Load Sample Products', 'නියැදි භාණ්ඩ එකතු කරන්න'),
                    secondaryActionIcon: Icons.auto_awesome_outlined,
                    onSecondaryAction: _isSeeding ? null : _loadSampleProducts,
                  );
                }

                if (filtered.isEmpty) {
                  return EmptyState(
                    icon: Icons.search_off_rounded,
                    title: s.t('No matching products', 'ගැලපෙන භාණ්ඩ හමුවුණේ නෑ'),
                    subtitle: s.t(
                      'Try another name or filter.',
                      'වෙනත් නමක් හෝ filter එකක් තෝරලා බලන්න.',
                    ),
                    actionLabel: s.t('Clear Filter', 'Filter ඉවත් කරන්න'),
                    actionIcon: Icons.refresh_rounded,
                    onAction: () {
                      _searchCtrl.clear();
                      setState(() {
                        _searchQuery = '';
                        _filter = _BillingFilter.all;
                        _selectedCategoryId = null;
                      });
                    },
                  );
                }

                final width = MediaQuery.sizeOf(context).width;
                final crossAxisCount = width >= 700 ? 3 : 2;

                return GridView.builder(
                  padding: EdgeInsets.fromLTRB(
                    12,
                    12,
                    12,
                    cart.items.isEmpty ? 16 : 92,
                  ),
                  gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: crossAxisCount,
                    childAspectRatio: 1.15,
                    crossAxisSpacing: 10,
                    mainAxisSpacing: 10,
                  ),
                  itemCount: filtered.length,
                  itemBuilder: (context, index) {
                    final product = filtered[index];
                    final inCartQty = cartQtyById[product.id];
                    final isOutOfStock = product.stockQty <= 0;
                    final isLowStock =
                        !isOutOfStock && product.stockQty <= product.lowStockAlert;

                    return _ProductGridCard(
                      product: product,
                      inCartQtyText: inCartQty != null
                          ? '${_formatQty(inCartQty, product.unit)} ${product.unit}'
                          : null,
                      stockText:
                          '${_formatQty(product.stockQty, product.unit)} ${product.unit}',
                      isOutOfStock: isOutOfStock,
                      isLowStock: isLowStock,
                      onTap: () => _onProductTap(product),
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
      // Sticky Cart Checkout Bar
      bottomSheet: cart.items.isEmpty
          ? null
          : Container(
              color: Colors.transparent,
              padding: const EdgeInsets.fromLTRB(12, 6, 12, 10),
              child: SafeArea(
                top: false,
                child: Material(
                  color: AppTheme.primaryDark,
                  borderRadius: BorderRadius.circular(18),
                  elevation: 6,
                  shadowColor: AppTheme.primaryDark.withValues(alpha: 0.35),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(18),
                    onTap: _showCartSheet,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 12,
                      ),
                      child: Row(
                        children: [
                          InkWell(
                            onTap: _holdCurrentCartFromBar,
                            borderRadius: BorderRadius.circular(10),
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 9,
                                vertical: 5,
                              ),
                              decoration: BoxDecoration(
                                color: Colors.amber.withValues(alpha: 0.25),
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const Icon(
                                    Icons.pause_rounded,
                                    color: Colors.amberAccent,
                                    size: 16,
                                  ),
                                  const SizedBox(width: 3),
                                  Text(
                                    s.t('Hold', 'තියාගන්න'),
                                    style: const TextStyle(
                                      color: Colors.amberAccent,
                                      fontSize: 12,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 5,
                            ),
                            decoration: BoxDecoration(
                              color: Colors.white.withValues(alpha: 0.18),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(
                                  Icons.shopping_cart_rounded,
                                  color: Colors.white,
                                  size: 16,
                                ),
                                const SizedBox(width: 6),
                                Text(
                                  '${cart.itemCount}',
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontWeight: FontWeight.w800,
                                    fontSize: 14,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text(
                                  'Total Bill',
                                  style: TextStyle(
                                    color: Colors.white70,
                                    fontSize: 11,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                                Text(
                                  CurrencyFormatter.format(cart.totalAmount),
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontWeight: FontWeight.w800,
                                    fontSize: 17,
                                    fontFeatures: [
                                      FontFeature.tabularFigures(),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 9,
                            ),
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: const Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  'Checkout',
                                  style: TextStyle(
                                    color: AppTheme.primaryDark,
                                    fontWeight: FontWeight.w800,
                                    fontSize: 14,
                                  ),
                                ),
                                SizedBox(width: 4),
                                Icon(
                                  Icons.arrow_forward_rounded,
                                  color: AppTheme.primaryDark,
                                  size: 18,
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
    );
  }
}

class _FilterPill extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _FilterPill({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return ChoiceChip(
      label: Text(label),
      selected: selected,
      onSelected: (_) => onTap(),
      showCheckmark: false,
      visualDensity: VisualDensity.compact,
      selectedColor: AppTheme.primaryGreen,
      labelStyle: TextStyle(
        fontSize: 12.5,
        fontWeight: FontWeight.w600,
        color: selected ? Colors.white : AppTheme.textSecondary,
      ),
    );
  }
}

class _ProductGridCard extends StatelessWidget {
  final Product product;
  final String? inCartQtyText;
  final String stockText;
  final bool isOutOfStock;
  final bool isLowStock;
  final VoidCallback onTap;

  const _ProductGridCard({
    required this.product,
    required this.inCartQtyText,
    required this.stockText,
    required this.isOutOfStock,
    required this.isLowStock,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final isInCart = inCartQtyText != null;
    final stockBg = isOutOfStock
        ? AppTheme.dangerBg
        : isLowStock
            ? AppTheme.warningBg
            : AppTheme.primaryLight;
    final stockFg = isOutOfStock
        ? AppTheme.dangerFg
        : isLowStock
            ? AppTheme.warningFg
            : AppTheme.primaryGreen;

    return Card(
      clipBehavior: Clip.antiAlias,
      color: isInCart ? const Color(0xFFF3FBF7) : Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(
          color: isInCart ? AppTheme.primaryGreen : AppTheme.borderSubtle,
          width: isInCart ? 1.8 : 1,
        ),
      ),
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Flexible(
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: stockBg,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        isOutOfStock ? 'Out of stock' : stockText,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: stockFg,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 6),
                  if (isInCart)
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: AppTheme.primaryGreen,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Text(
                        inCartQtyText!,
                        style: const TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: Colors.white,
                        ),
                      ),
                    )
                  else if (product.unit != 'pcs')
                    Icon(
                      Icons.scale_rounded,
                      size: 16,
                      color: Colors.grey.shade400,
                    ),
                ],
              ),
              const Spacer(),
              Text(
                product.name,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontWeight: FontWeight.w700,
                  fontSize: 14.5,
                  color: AppTheme.textPrimary,
                  height: 1.25,
                ),
              ),
              const SizedBox(height: 6),
              Row(
                crossAxisAlignment: CrossAxisAlignment.baseline,
                textBaseline: TextBaseline.alphabetic,
                children: [
                  Flexible(
                    child: Text(
                      CurrencyFormatter.format(product.sellingPrice),
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: AppTheme.primaryGreen,
                        fontWeight: FontWeight.w800,
                        fontSize: 15.5,
                        fontFeatures: [FontFeature.tabularFigures()],
                      ),
                    ),
                  ),
                  Text(
                    ' / ${product.unit}',
                    style: const TextStyle(
                      color: AppTheme.textSecondary,
                      fontSize: 11.5,
                      fontWeight: FontWeight.w500,
                    ),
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

class _CartSheet extends ConsumerStatefulWidget {
  const _CartSheet();

  @override
  ConsumerState<_CartSheet> createState() => _CartSheetState();
}

class _CartSheetState extends ConsumerState<_CartSheet> {
  String _paymentMethod = 'cash'; // 'cash', 'card', 'qr', 'credit'
  String? _selectedCustomerId;
  bool _isProcessing = false;
  bool _showDiscountField = false;

  late final TextEditingController _discountCtrl;
  final _cashReceivedCtrl = TextEditingController();
  final _creditUpfrontCtrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    final currentDiscount = ref.read(cartProvider).discount;
    _showDiscountField = currentDiscount > 0;
    _discountCtrl = TextEditingController(
      text: currentDiscount > 0 ? currentDiscount.toStringAsFixed(0) : '',
    );
  }

  @override
  void dispose() {
    _discountCtrl.dispose();
    _cashReceivedCtrl.dispose();
    _creditUpfrontCtrl.dispose();
    super.dispose();
  }

  String _formatQty(double qty, String unit) {
    if (unit == 'pcs' || qty == qty.roundToDouble()) {
      return qty.toStringAsFixed(0);
    }
    return qty.toStringAsFixed(2);
  }

  Future<void> _editWeightedItem(CartItem item) async {
    final newQty = await showDialog<double>(
      context: context,
      builder: (_) => WeightInputDialog(
        productName: item.name,
        unit: item.unit,
        unitPrice: item.unitPrice,
        initialQty: item.qty,
        maxQty: item.maxStock.isFinite ? item.maxStock : null,
        isSinhala: ref.read(appLanguageProvider) == AppLanguage.si,
      ),
    );
    if (newQty != null && newQty > 0) {
      final ok = ref
          .read(cartProvider.notifier)
          .updateQty(item.productId, newQty);
      if (!ok && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: AppTheme.warningFg,
            content: Text(
              'උපරිම stock (${_formatQty(item.maxStock, item.unit)} ${item.unit}) ඉක්මවිය නොහැක.',
            ),
          ),
        );
      }
    }
  }

  void _setQuickCash(double amount) {
    _cashReceivedCtrl.text = amount == amount.roundToDouble()
        ? amount.toStringAsFixed(0)
        : amount.toStringAsFixed(2);
    setState(() {});
  }

  void _setCreditUpfront(double amount) {
    if (amount <= 0) {
      _creditUpfrontCtrl.clear();
    } else {
      _creditUpfrontCtrl.text = amount == amount.roundToDouble()
          ? amount.toStringAsFixed(0)
          : amount.toStringAsFixed(2);
    }
    setState(() {});
  }

  Future<void> _completeSale(CartState cart) async {
    if (_isProcessing) return;
    final s = ref.read(appStringsProvider);

    if (_paymentMethod == 'credit' && _selectedCustomerId == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            s.t('Please select a customer.', 'කරුණාකර Customer කෙනෙක් තෝරන්න.'),
          ),
          backgroundColor: AppTheme.dangerFg,
        ),
      );
      return;
    }

    final totalToPrint = cart.totalAmount;
    final enteredCash = double.tryParse(_cashReceivedCtrl.text.trim());
    if (_paymentMethod == 'cash' &&
        enteredCash != null &&
        enteredCash < totalToPrint) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            s.t(
              'Cash received is less than the bill total.',
              'ලැබුණු මුදල මුළු බිල් මුදලට වඩා අඩුයි.',
            ),
          ),
          backgroundColor: AppTheme.dangerFg,
        ),
      );
      return;
    }

    final creditUpfrontText = _creditUpfrontCtrl.text.trim();
    final creditUpfront =
        creditUpfrontText.isEmpty ? 0.0 : double.tryParse(creditUpfrontText);
    if (_paymentMethod == 'credit') {
      if (creditUpfront == null || creditUpfront < 0) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              s.t(
                'Enter a valid upfront cash amount.',
                'වලංගු අත්පිට මුදලක් ඇතුළත් කරන්න.',
              ),
            ),
            backgroundColor: AppTheme.dangerFg,
          ),
        );
        return;
      }
      if (creditUpfront >= totalToPrint && totalToPrint > 0) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              s.t(
                'Upfront payment covers the full bill. Please use Cash payment instead.',
                'සම්පූර්ණ බිලම ගෙවනවා නම් Cash (මුදල්) තෝරන්න.',
              ),
            ),
            backgroundColor: AppTheme.warningFg,
          ),
        );
        return;
      }
    }

    setState(() => _isProcessing = true);

    try {
      final itemsToPrint = List.of(cart.items);
      final subtotalToPrint = cart.subtotal;
      final discountToPrint = cart.discount;
      final double paidAmount = switch (_paymentMethod) {
        'cash' => enteredCash ?? totalToPrint,
        'card' || 'qr' => totalToPrint,
        'credit' => creditUpfront ?? 0.0,
        _ => totalToPrint,
      };

      final operatorName = ref.read(activeOperatorNameProvider);
      final billNo = await ref.read(checkoutProvider.notifier).checkout(
            paymentMethod: _paymentMethod,
            paidAmount: paidAmount,
            customerId: _selectedCustomerId,
          );

      if (!mounted) return;

      if (billNo == null) {
        final err = ref.read(checkoutProvider).error;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: AppTheme.dangerFg,
            content: Text('බිල් save කරන්න බැරි වුණා: ${err ?? 'Unknown error'}'),
          ),
        );
        return;
      }

      ref.invalidate(dailyReportProvider);
      ref.invalidate(syncStatusProvider);

      final shopSettings = ref.read(shopSettingsProvider);
      bool printed = false;
      if (PrinterService.isSupported && shopSettings.autoPrintReceipt) {
        try {
          final bytes = await ReceiptBuilder.buildGroceryReceipt(
            shopName: shopSettings.shopName,
            shopAddress: shopSettings.shopAddress,
            shopPhone: shopSettings.shopPhone,
            billNumber: billNo,
            cashierName: operatorName,
            items: itemsToPrint,
            subtotal: subtotalToPrint,
            discount: discountToPrint,
            totalAmount: totalToPrint,
            paidAmount: paidAmount,
            paymentMethod: _paymentMethod,
            footerMessage: shopSettings.receiptFooter,
            paperSize: shopSettings.paperSize,
            logoBytes: shopSettings.logoBytes,
          );
          printed = await PrinterService.printBytes(bytes);
        } catch (_) {
          printed = false;
        }
      }

      if (!mounted) return;
      String? selectedCustomerName;
      String? selectedCustomerPhone;
      if (_selectedCustomerId != null) {
        final customers = ref.read(customersListProvider).asData?.value;
        if (customers != null) {
          for (final c in customers) {
            if (c.id == _selectedCustomerId) {
              selectedCustomerName = c.name;
              selectedCustomerPhone = c.phone;
              break;
            }
          }
        }
      }

      Navigator.pop(
        context,
        _CompletedBillData(
          shopSettings: shopSettings,
          billNumber: billNo,
          createdAt: DateTime.now(),
          items: itemsToPrint,
          subtotal: subtotalToPrint,
          discount: discountToPrint,
          totalAmount: totalToPrint,
          paidAmount: paidAmount,
          paymentMethod: _paymentMethod,
          customerName: selectedCustomerName,
          customerPhone: selectedCustomerPhone,
          cashierName: operatorName,
          printed: printed,
        ),
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: AppTheme.dangerFg,
            content: Text('Checkout දෝෂයක්: $e'),
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isProcessing = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = ref.watch(appStringsProvider);
    final cart = ref.watch(cartProvider);
    final customersAsync = ref.watch(customersListProvider);
    final enteredCash = double.tryParse(_cashReceivedCtrl.text.trim());
    final effectivePaid =
        _paymentMethod == 'cash' ? (enteredCash ?? cart.totalAmount) : 0.0;
    final cashBalance =
        _paymentMethod == 'cash' ? effectivePaid - cart.totalAmount : 0.0;
    final isCashShort =
        _paymentMethod == 'cash' && enteredCash != null && cashBalance < -1e-9;

    final creditUpfrontText = _creditUpfrontCtrl.text.trim();
    final creditUpfrontParsed =
        creditUpfrontText.isEmpty ? 0.0 : double.tryParse(creditUpfrontText);
    final isCreditUpfrontInvalid = _paymentMethod == 'credit' &&
        (creditUpfrontParsed == null ||
            creditUpfrontParsed < 0 ||
            (cart.totalAmount > 0 && creditUpfrontParsed >= cart.totalAmount));
    final creditUpfrontVal =
        (creditUpfrontParsed != null && creditUpfrontParsed > 0)
            ? creditUpfrontParsed.clamp(0.0, cart.totalAmount)
            : 0.0;
    final creditAddedDue =
        (cart.totalAmount - creditUpfrontVal).clamp(0.0, double.infinity);

    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.85,
      minChildSize: 0.5,
      maxChildSize: 0.95,
      builder: (context, scrollController) {
        return Padding(
          padding: EdgeInsets.only(
            bottom: MediaQuery.viewInsetsOf(context).bottom,
          ),
          child: Column(
            children: [
              // Drag handle
              const SizedBox(height: 10),
              Container(
                width: 42,
                height: 4,
                decoration: BoxDecoration(
                  color: Colors.grey.shade300,
                  borderRadius: BorderRadius.circular(4),
                ),
              ),
              // Header
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 12, 12, 8),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Current Bill',
                            style: TextStyle(
                              fontSize: 20,
                              fontWeight: FontWeight.w800,
                              color: AppTheme.textPrimary,
                            ),
                          ),
                          Text(
                            '${cart.itemCount} items selected',
                            style: const TextStyle(
                              fontSize: 12.5,
                              color: AppTheme.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (cart.items.isNotEmpty)
                      TextButton.icon(
                        onPressed: () async {
                          final held = await showHoldBillDialog(context, ref);
                          if (held != null && context.mounted) {
                            Navigator.pop(context);
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                backgroundColor: AppTheme.warningFg,
                                content: Text(
                                  s.t(
                                    'Held "${held.label}" — ready for next customer!',
                                    '"${held.label}" තාවකාලිකව තැබුවා — ඊළඟ බිල දාන්න!',
                                  ),
                                ),
                              ),
                            );
                          }
                        },
                        icon: const Icon(
                          Icons.pause_circle_outline_rounded,
                          color: AppTheme.warningFg,
                          size: 18,
                        ),
                        label: Text(
                          s.t('Hold', 'තියාගන්න'),
                          style: const TextStyle(color: AppTheme.warningFg),
                        ),
                      ),
                    TextButton.icon(
                      onPressed: () {
                        ref.read(cartProvider.notifier).clearCart();
                        Navigator.pop(context);
                      },
                      icon: const Icon(Icons.delete_sweep_outlined,
                          color: AppTheme.dangerFg, size: 18),
                      label: Text(
                        s.t('Clear', 'මකන්න'),
                        style: const TextStyle(color: AppTheme.dangerFg),
                      ),
                    ),
                  ],
                ),
              ),
              const Divider(height: 1),
              // Scrollable body
              Expanded(
                child: cart.items.isEmpty
                    ? const EmptyState(
                        icon: Icons.shopping_cart_outlined,
                        title: 'Cart එක හිස්',
                        subtitle: 'බිල් දාන්න භාණ්ඩ තෝරන්න.',
                      )
                    : ListView(
                        controller: scrollController,
                        padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
                        children: [
                          ...cart.items.map((item) {
                            return Padding(
                              padding: const EdgeInsets.only(bottom: 10),
                              child: Card(
                                child: Padding(
                                  padding: const EdgeInsets.all(12),
                                  child: Row(
                                    children: [
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              item.name,
                                              style: const TextStyle(
                                                fontWeight: FontWeight.w700,
                                                fontSize: 14.5,
                                                color: AppTheme.textPrimary,
                                              ),
                                            ),
                                            const SizedBox(height: 3),
                                            Text(
                                              '${CurrencyFormatter.format(item.unitPrice)} / ${item.unit}'
                                              '${item.maxStock.isFinite ? ' • Stock: ${_formatQty(item.maxStock, item.unit)}' : ''}',
                                              style: TextStyle(
                                                fontSize: 12,
                                                color: item.isAtMaxStock
                                                    ? AppTheme.warningFg
                                                    : AppTheme.textSecondary,
                                                fontWeight: item.isAtMaxStock
                                                    ? FontWeight.w600
                                                    : FontWeight.normal,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                      // Quantity controls
                                      if (item.unit == 'pcs')
                                        Container(
                                          decoration: BoxDecoration(
                                            color: AppTheme.surfaceBg,
                                            borderRadius:
                                                BorderRadius.circular(10),
                                            border: Border.all(
                                              color: AppTheme.borderSubtle,
                                            ),
                                          ),
                                          child: Row(
                                            mainAxisSize: MainAxisSize.min,
                                            children: [
                                              InkWell(
                                                onTap: () => ref
                                                    .read(cartProvider.notifier)
                                                    .updateQty(
                                                      item.productId,
                                                      item.qty - 1,
                                                    ),
                                                borderRadius:
                                                    BorderRadius.circular(10),
                                                child: const Padding(
                                                  padding: EdgeInsets.all(6),
                                                  child: Icon(
                                                    Icons.remove_rounded,
                                                    size: 18,
                                                    color: AppTheme.textPrimary,
                                                  ),
                                                ),
                                              ),
                                              Padding(
                                                padding:
                                                    const EdgeInsets.symmetric(
                                                  horizontal: 8,
                                                ),
                                                child: Text(
                                                  _formatQty(
                                                      item.qty, item.unit),
                                                  style: const TextStyle(
                                                    fontWeight: FontWeight.w800,
                                                    fontSize: 14,
                                                  ),
                                                ),
                                              ),
                                              InkWell(
                                                onTap: () {
                                                  final ok = ref
                                                      .read(
                                                        cartProvider.notifier,
                                                      )
                                                      .updateQty(
                                                        item.productId,
                                                        item.qty + 1,
                                                      );
                                                  if (!ok) {
                                                    ScaffoldMessenger.of(
                                                      context,
                                                    ).showSnackBar(
                                                      SnackBar(
                                                        backgroundColor:
                                                            AppTheme.warningFg,
                                                        content: Text(
                                                          'උපරිම stock (${_formatQty(item.maxStock, item.unit)} ${item.unit}) පසු කළ නොහැක.',
                                                        ),
                                                      ),
                                                    );
                                                  }
                                                },
                                                borderRadius:
                                                    BorderRadius.circular(10),
                                                child: Padding(
                                                  padding:
                                                      const EdgeInsets.all(6),
                                                  child: Icon(
                                                    Icons.add_rounded,
                                                    size: 18,
                                                    color: item.qty + 1 <=
                                                            item.maxStock + 1e-9
                                                        ? AppTheme.primaryGreen
                                                        : Colors.grey.shade400,
                                                  ),
                                                ),
                                              ),
                                            ],
                                          ),
                                        )
                                      else
                                        InkWell(
                                          onTap: () => _editWeightedItem(item),
                                          borderRadius:
                                              BorderRadius.circular(10),
                                          child: Container(
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 10,
                                              vertical: 6,
                                            ),
                                            decoration: BoxDecoration(
                                              color: AppTheme.primaryLight,
                                              borderRadius:
                                                  BorderRadius.circular(10),
                                            ),
                                            child: Row(
                                              mainAxisSize: MainAxisSize.min,
                                              children: [
                                                Text(
                                                  '${_formatQty(item.qty, item.unit)} ${item.unit}',
                                                  style: const TextStyle(
                                                    fontWeight: FontWeight.w700,
                                                    fontSize: 13,
                                                    color:
                                                        AppTheme.primaryGreen,
                                                  ),
                                                ),
                                                const SizedBox(width: 4),
                                                const Icon(
                                                  Icons.edit_rounded,
                                                  size: 14,
                                                  color: AppTheme.primaryGreen,
                                                ),
                                              ],
                                            ),
                                          ),
                                        ),
                                      const SizedBox(width: 10),
                                      Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.end,
                                        children: [
                                          Text(
                                            CurrencyFormatter.format(
                                              item.totalPrice,
                                            ),
                                            style: const TextStyle(
                                              fontWeight: FontWeight.w800,
                                              fontSize: 14,
                                              color: AppTheme.textPrimary,
                                              fontFeatures: [
                                                FontFeature.tabularFigures(),
                                              ],
                                            ),
                                          ),
                                          InkWell(
                                            onTap: () => ref
                                                .read(cartProvider.notifier)
                                                .removeItem(item.productId),
                                            child: const Padding(
                                              padding: EdgeInsets.only(top: 4),
                                              child: Text(
                                                'Remove',
                                                style: TextStyle(
                                                  fontSize: 11.5,
                                                  color: AppTheme.dangerFg,
                                                  fontWeight: FontWeight.w600,
                                                ),
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            );
                          }),

                          // Optional Discount Toggle & Input
                          if (!_showDiscountField)
                            Align(
                              alignment: Alignment.centerLeft,
                              child: TextButton.icon(
                                onPressed: () =>
                                    setState(() => _showDiscountField = true),
                                icon: const Icon(Icons.local_offer_outlined,
                                    size: 18),
                                label: const Text('Add Discount (වට්ටමක් දෙන්න)'),
                              ),
                            )
                          else
                            Padding(
                              padding: const EdgeInsets.only(bottom: 12),
                              child: TextField(
                                controller: _discountCtrl,
                                keyboardType:
                                    const TextInputType.numberWithOptions(
                                  decimal: true,
                                ),
                                decoration: InputDecoration(
                                  labelText: 'Discount (Rs.)',
                                  prefixIcon: const Icon(
                                      Icons.local_offer_outlined,
                                      size: 20),
                                  suffixIcon: IconButton(
                                    icon: const Icon(Icons.close, size: 18),
                                    onPressed: () {
                                      _discountCtrl.clear();
                                      ref
                                          .read(cartProvider.notifier)
                                          .setDiscount(0.0);
                                      setState(
                                        () => _showDiscountField = false,
                                      );
                                    },
                                  ),
                                ),
                                onChanged: (val) {
                                  final d = double.tryParse(val.trim()) ?? 0.0;
                                  ref
                                      .read(cartProvider.notifier)
                                      .setDiscount(d.clamp(0.0, cart.subtotal));
                                },
                              ),
                            ),

                          const SizedBox(height: 4),
                          // Payment Method Selector (Cash, Card, LankaQR, Credit)
                          Text(
                            s.t('Payment Method', 'ගෙවීමේ ක්‍රමය'),
                            style: const TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                              color: AppTheme.textSecondary,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Row(
                            children: [
                              for (final opt in [
                                (
                                  'cash',
                                  s.t('Cash', 'මුදල්'),
                                  Icons.payments_outlined,
                                  AppTheme.primaryGreen,
                                ),
                                (
                                  'card',
                                  s.t('Card', 'කාඩ්'),
                                  Icons.credit_card_rounded,
                                  AppTheme.infoFg,
                                ),
                                (
                                  'qr',
                                  'LankaQR',
                                  Icons.qr_code_2_rounded,
                                  const Color(0xFF7C3AED),
                                ),
                                (
                                  'credit',
                                  s.t('Credit', 'ණයට'),
                                  Icons.menu_book_outlined,
                                  AppTheme.dangerFg,
                                ),
                              ])
                                Expanded(
                                  child: Padding(
                                    padding: EdgeInsets.only(
                                      right: opt.$1 == 'credit' ? 0 : 6,
                                    ),
                                    child: InkWell(
                                      onTap: () {
                                        setState(() {
                                          _paymentMethod = opt.$1;
                                          if (_paymentMethod != 'credit') {
                                            _selectedCustomerId = null;
                                            _creditUpfrontCtrl.clear();
                                          }
                                        });
                                      },
                                      borderRadius: BorderRadius.circular(12),
                                      child: AnimatedContainer(
                                        duration:
                                            const Duration(milliseconds: 140),
                                        padding: const EdgeInsets.symmetric(
                                          vertical: 10,
                                          horizontal: 4,
                                        ),
                                        decoration: BoxDecoration(
                                          color: _paymentMethod == opt.$1
                                              ? opt.$4
                                              : AppTheme.surfaceBg,
                                          borderRadius:
                                              BorderRadius.circular(12),
                                          border: Border.all(
                                            color: _paymentMethod == opt.$1
                                                ? opt.$4
                                                : AppTheme.borderSubtle,
                                            width: _paymentMethod == opt.$1
                                                ? 1.5
                                                : 1,
                                          ),
                                        ),
                                        child: Column(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            Icon(
                                              opt.$3,
                                              size: 20,
                                              color: _paymentMethod == opt.$1
                                                  ? Colors.white
                                                  : opt.$4,
                                            ),
                                            const SizedBox(height: 4),
                                            Text(
                                              opt.$2,
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: TextStyle(
                                                fontSize: 11.5,
                                                fontWeight: FontWeight.w700,
                                                color: _paymentMethod == opt.$1
                                                    ? Colors.white
                                                    : AppTheme.textPrimary,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                            ],
                          ),

                          if (_paymentMethod == 'card' ||
                              _paymentMethod == 'qr') ...[
                            const SizedBox(height: 12),
                            Container(
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(
                                color: _paymentMethod == 'card'
                                    ? AppTheme.infoBg
                                    : const Color(0xFFF3E8FF),
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Row(
                                children: [
                                  Icon(
                                    _paymentMethod == 'card'
                                        ? Icons.credit_card_rounded
                                        : Icons.qr_code_2_rounded,
                                    size: 20,
                                    color: _paymentMethod == 'card'
                                        ? AppTheme.infoFg
                                        : const Color(0xFF7C3AED),
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Text(
                                      _paymentMethod == 'card'
                                          ? s.t(
                                              'Confirm Card POS terminal approval before saving this bill.',
                                              'Card යන්ත්‍රයේ ගෙවීම සාර්ථක වූ පසු බිල save කරන්න.',
                                            )
                                          : s.t(
                                              'Confirm LankaQR transfer notification before saving this bill.',
                                              'LankaQR ගෙවීම ලැබුණු බව තහවුරු කර බිල save කරන්න.',
                                            ),
                                      style: TextStyle(
                                        fontSize: 12.5,
                                        fontWeight: FontWeight.w600,
                                        color: _paymentMethod == 'card'
                                            ? AppTheme.infoFg
                                            : const Color(0xFF6D28D9),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],

                          // Cash Tendered & Change Calculator
                          if (_paymentMethod == 'cash') ...[
                            const SizedBox(height: 12),
                            TextField(
                              controller: _cashReceivedCtrl,
                              keyboardType:
                                  const TextInputType.numberWithOptions(
                                decimal: true,
                              ),
                              decoration: InputDecoration(
                                labelText:
                                    'Cash Received / ලැබුණු මුදල (Optional)',
                                hintText:
                                    'Exact: ${cart.totalAmount.toStringAsFixed(2)}',
                                prefixIcon:
                                    const Icon(Icons.account_balance_wallet_outlined),
                                suffixIcon: _cashReceivedCtrl.text.isNotEmpty
                                    ? IconButton(
                                        icon: const Icon(Icons.close, size: 18),
                                        onPressed: () {
                                          _cashReceivedCtrl.clear();
                                          setState(() {});
                                        },
                                      )
                                    : null,
                              ),
                              onChanged: (_) => setState(() {}),
                            ),
                            const SizedBox(height: 8),
                            Wrap(
                              spacing: 8,
                              runSpacing: 6,
                              children: [
                                ActionChip(
                                  label: const Text('Exact'),
                                  onPressed: () =>
                                      _setQuickCash(cart.totalAmount),
                                ),
                                ActionChip(
                                  label: const Text('Rs. 500'),
                                  onPressed: () => _setQuickCash(500),
                                ),
                                ActionChip(
                                  label: const Text('Rs. 1,000'),
                                  onPressed: () => _setQuickCash(1000),
                                ),
                                ActionChip(
                                  label: const Text('Rs. 2,000'),
                                  onPressed: () => _setQuickCash(2000),
                                ),
                                ActionChip(
                                  label: const Text('Rs. 5,000'),
                                  onPressed: () => _setQuickCash(5000),
                                ),
                              ],
                            ),
                          ],

                          // Credit Customer Selector
                          if (_paymentMethod == 'credit') ...[
                            const SizedBox(height: 12),
                            customersAsync.when(
                              loading: () => const LinearProgressIndicator(),
                              error: (e, _) =>
                                  Text('Error loading customers: $e'),
                              data: (customers) {
                                if (customers.isEmpty) {
                                  return Container(
                                    padding: const EdgeInsets.all(14),
                                    decoration: BoxDecoration(
                                      color: AppTheme.warningBg,
                                      borderRadius: BorderRadius.circular(14),
                                    ),
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        const Text(
                                          'මුලින්ම ණය පොතට Customer කෙනෙක් එකතු කරන්න.',
                                          style: TextStyle(
                                            color: AppTheme.warningFg,
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                        const SizedBox(height: 8),
                                        OutlinedButton.icon(
                                          onPressed: () {
                                            Navigator.push(
                                              context,
                                              MaterialPageRoute(
                                                builder: (_) =>
                                                    const CustomersScreen(),
                                              ),
                                            );
                                          },
                                          icon: const Icon(
                                              Icons.person_add_outlined,
                                              size: 18),
                                          label: const Text('Open Credit Ledger'),
                                        ),
                                      ],
                                    ),
                                  );
                                }
                                return DropdownButtonFormField<String>(
                                  initialValue: _selectedCustomerId,
                                  decoration: InputDecoration(
                                    labelText:
                                        s.t('Select Customer', 'Customer තෝරන්න'),
                                    prefixIcon: const Icon(Icons.person_outline),
                                  ),
                                  items: customers
                                      .map(
                                        (c) => DropdownMenuItem(
                                          value: c.id,
                                          child: Text(
                                            '${c.name} (${s.t('Due', 'ණය')}: ${CurrencyFormatter.format(c.creditBalance)})',
                                            overflow: TextOverflow.ellipsis,
                                          ),
                                        ),
                                      )
                                      .toList(),
                                  onChanged: (val) {
                                    setState(() => _selectedCustomerId = val);
                                  },
                                );
                              },
                            ),
                            const SizedBox(height: 12),
                            TextField(
                              controller: _creditUpfrontCtrl,
                              keyboardType:
                                  const TextInputType.numberWithOptions(
                                decimal: true,
                              ),
                              decoration: InputDecoration(
                                labelText: s.t(
                                  'Cash Paid Now / Partial Payment (Optional)',
                                  'දැන් අතින් ගෙවන මුදල (විකල්පයි)',
                                ),
                                hintText: s.t(
                                  'Leave empty for full credit',
                                  'සම්පූර්ණ ණයට නම් හිස්ව තබන්න',
                                ),
                                prefixText: 'Rs. ',
                                prefixIcon: const Icon(Icons.payments_outlined),
                                errorText: isCreditUpfrontInvalid
                                    ? s.t(
                                        'Must be less than bill total (${CurrencyFormatter.format(cart.totalAmount)})',
                                        'මුළු බිලට (${CurrencyFormatter.format(cart.totalAmount)}) වඩා අඩු මුදලක් දාන්න',
                                      )
                                    : null,
                                suffixIcon: _creditUpfrontCtrl.text.isNotEmpty
                                    ? IconButton(
                                        icon: const Icon(Icons.close, size: 18),
                                        onPressed: () => _setCreditUpfront(0),
                                      )
                                    : null,
                              ),
                              onChanged: (_) => setState(() {}),
                            ),
                            const SizedBox(height: 8),
                            Wrap(
                              spacing: 8,
                              runSpacing: 6,
                              children: [
                                ActionChip(
                                  label: Text(s.t('Full Credit', 'සම්පූර්ණ ණය')),
                                  onPressed: () => _setCreditUpfront(0),
                                ),
                                if (cart.totalAmount >= 200)
                                  ActionChip(
                                    label: const Text('50%'),
                                    onPressed: () => _setCreditUpfront(
                                      (cart.totalAmount / 2).roundToDouble(),
                                    ),
                                  ),
                                if (cart.totalAmount > 500)
                                  ActionChip(
                                    label: const Text('Rs. 500'),
                                    onPressed: () => _setCreditUpfront(500),
                                  ),
                                if (cart.totalAmount > 1000)
                                  ActionChip(
                                    label: const Text('Rs. 1,000'),
                                    onPressed: () => _setCreditUpfront(1000),
                                  ),
                              ],
                            ),
                          ],
                        ],
                      ),
              ),

              // Summary Footer & Checkout Button
              Container(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
                decoration: const BoxDecoration(
                  color: Colors.white,
                  border: Border(
                    top: BorderSide(color: AppTheme.borderSubtle),
                  ),
                ),
                child: SafeArea(
                  top: false,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (cart.discount > 0) ...[
                        _BillSummaryRow(
                          label: 'Subtotal',
                          value: CurrencyFormatter.format(cart.subtotal),
                        ),
                        const SizedBox(height: 4),
                        _BillSummaryRow(
                          label: 'Discount (වට්ටම)',
                          value: '-${CurrencyFormatter.format(cart.discount)}',
                          labelColor: AppTheme.dangerFg,
                          valueColor: AppTheme.dangerFg,
                        ),
                        const SizedBox(height: 6),
                      ],
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text(
                            'Total (මුළු මුදල)',
                            style: TextStyle(
                              fontSize: 16.5,
                              fontWeight: FontWeight.w800,
                              color: AppTheme.textPrimary,
                            ),
                          ),
                          Text(
                            CurrencyFormatter.format(cart.totalAmount),
                            style: const TextStyle(
                              fontSize: 21,
                              fontWeight: FontWeight.w800,
                              color: AppTheme.primaryGreen,
                              fontFeatures: [FontFeature.tabularFigures()],
                            ),
                          ),
                        ],
                      ),
                      if (cart.items.isNotEmpty) ...[
                        const Padding(
                          padding: EdgeInsets.symmetric(vertical: 8),
                          child: Divider(height: 1),
                        ),
                        if (_paymentMethod == 'cash') ...[
                          _BillSummaryRow(
                            label: 'Cash Given (දුන් මුදල)',
                            value: enteredCash == null
                                ? '${CurrencyFormatter.format(effectivePaid)} (Exact)'
                                : CurrencyFormatter.format(effectivePaid),
                          ),
                          const SizedBox(height: 6),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 8,
                            ),
                            decoration: BoxDecoration(
                              color: isCashShort
                                  ? AppTheme.dangerBg
                                  : AppTheme.primaryLight,
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text(
                                  isCashShort
                                      ? 'Short by (මදි මුදල)'
                                      : 'Balance (ඉතිරි මුදල)',
                                  style: TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w700,
                                    color: isCashShort
                                        ? AppTheme.dangerFg
                                        : AppTheme.primaryDark,
                                  ),
                                ),
                                Text(
                                  CurrencyFormatter.format(cashBalance.abs()),
                                  style: TextStyle(
                                    fontSize: 16,
                                    fontWeight: FontWeight.w800,
                                    color: isCashShort
                                        ? AppTheme.dangerFg
                                        : AppTheme.primaryDark,
                                    fontFeatures: const [
                                      FontFeature.tabularFigures(),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ] else if (_paymentMethod == 'card' ||
                            _paymentMethod == 'qr') ...[
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 8,
                            ),
                            decoration: BoxDecoration(
                              color: _paymentMethod == 'card'
                                  ? AppTheme.infoBg
                                  : const Color(0xFFF3E8FF),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text(
                                  _paymentMethod == 'card'
                                      ? s.t('Card Payment', 'කාඩ් ගෙවීම')
                                      : s.t('LankaQR Payment', 'LankaQR ගෙවීම'),
                                  style: TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w700,
                                    color: _paymentMethod == 'card'
                                        ? AppTheme.infoFg
                                        : const Color(0xFF6D28D9),
                                  ),
                                ),
                                Text(
                                  CurrencyFormatter.format(cart.totalAmount),
                                  style: TextStyle(
                                    fontSize: 16,
                                    fontWeight: FontWeight.w800,
                                    color: _paymentMethod == 'card'
                                        ? AppTheme.infoFg
                                        : const Color(0xFF6D28D9),
                                    fontFeatures: const [
                                      FontFeature.tabularFigures(),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ] else ...[
                          if (creditUpfrontVal > 0) ...[
                            _BillSummaryRow(
                              label: s.t(
                                'Cash Paid Now',
                                'දැන් අතින් ගෙවන මුදල',
                              ),
                              value: CurrencyFormatter.format(creditUpfrontVal),
                              valueColor: AppTheme.primaryGreen,
                            ),
                            const SizedBox(height: 6),
                          ],
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 8,
                            ),
                            decoration: BoxDecoration(
                              color: AppTheme.dangerBg,
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text(
                                  creditUpfrontVal > 0
                                      ? s.t(
                                          'Added to Credit Book',
                                          'ණය පොතට එකතු වන මුදල',
                                        )
                                      : s.t('Credit Due', 'ණයට'),
                                  style: const TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w700,
                                    color: AppTheme.dangerFg,
                                  ),
                                ),
                                Text(
                                  CurrencyFormatter.format(creditAddedDue),
                                  style: const TextStyle(
                                    fontSize: 16,
                                    fontWeight: FontWeight.w800,
                                    color: AppTheme.dangerFg,
                                    fontFeatures: [
                                      FontFeature.tabularFigures(),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ],
                      const SizedBox(height: 12),
                      SizedBox(
                        width: double.infinity,
                        height: 52,
                        child: FilledButton.icon(
                          onPressed: cart.items.isEmpty ||
                                  _isProcessing ||
                                  isCashShort ||
                                  isCreditUpfrontInvalid
                              ? null
                              : () => _completeSale(cart),
                          icon: _isProcessing
                              ? const SizedBox(
                                  width: 20,
                                  height: 20,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2.4,
                                    color: Colors.white,
                                  ),
                                )
                              : Icon(
                                  switch (_paymentMethod) {
                                    'card' => Icons.credit_card_rounded,
                                    'qr' => Icons.qr_code_2_rounded,
                                    'credit' => Icons.menu_book_rounded,
                                    _ => Icons.check_circle_outline_rounded,
                                  },
                                ),
                          label: Text(
                            _isProcessing
                                ? s.t('Saving Bill...', 'බිල සුරකිමින්...')
                                : switch (_paymentMethod) {
                                    'card' => s.t(
                                        'Complete Card Sale',
                                        'කාඩ් බිල සම්පූර්ණ කරන්න',
                                      ),
                                    'qr' => s.t(
                                        'Complete LankaQR Sale',
                                        'LankaQR බිල සම්පූර්ණ කරන්න',
                                      ),
                                    'credit' => creditUpfrontVal > 0
                                        ? s.t(
                                            'Save Partial Credit Bill',
                                            'අර්ධ ණය බිල Save කරන්න',
                                          )
                                        : s.t(
                                            'Save Credit Bill',
                                            'ණය බිල Save කරන්න',
                                          ),
                                    _ => s.t(
                                        'Complete Cash Sale',
                                        'මුදල් බිල සම්පූර්ණ කරන්න',
                                      ),
                                  },
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _BillSummaryRow extends StatelessWidget {
  final String label;
  final String value;
  final Color? labelColor;
  final Color? valueColor;

  const _BillSummaryRow({
    required this.label,
    required this.value,
    this.labelColor,
    this.valueColor,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Flexible(
          child: Text(
            label,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 13.5,
              fontWeight: FontWeight.w600,
              color: labelColor ?? AppTheme.textSecondary,
            ),
          ),
        ),
        const SizedBox(width: 8),
        Text(
          value,
          style: TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w700,
            color: valueColor ?? AppTheme.textPrimary,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
      ],
    );
  }
}

class _CompletedBillData {
  final ShopSettings shopSettings;
  final String billNumber;
  final DateTime createdAt;
  final List<CartItem> items;
  final double subtotal;
  final double discount;
  final double totalAmount;
  final double paidAmount;
  final String paymentMethod;
  final String? customerName;
  final String? customerPhone;
  final String? cashierName;
  final bool printed;

  const _CompletedBillData({
    required this.shopSettings,
    required this.billNumber,
    required this.createdAt,
    required this.items,
    required this.subtotal,
    required this.discount,
    required this.totalAmount,
    required this.paidAmount,
    required this.paymentMethod,
    required this.printed,
    this.customerName,
    this.customerPhone,
    this.cashierName,
  });
}
