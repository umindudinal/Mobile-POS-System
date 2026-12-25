import 'package:drift/drift.dart' as drift;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';
import '../../../core/database/app_database.dart';
import '../../../core/database/database_provider.dart';
import '../../../core/l10n/app_language_provider.dart';
import '../../../core/services/sync_service.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/currency_formatter.dart';
import '../../../shared/widgets/owner_lock_gate.dart';
import '../../../shared/widgets/primary_button.dart';
import '../../billing/presentation/barcode_scanner_sheet.dart';
import '../../reports/providers/reports_provider.dart';
import '../providers/categories_provider.dart';

class AddEditProductScreen extends ConsumerStatefulWidget {
  final Product? existingProduct;
  final String? initialBarcode;
  final String? initialCategoryId;

  const AddEditProductScreen({
    super.key,
    this.existingProduct,
    this.initialBarcode,
    this.initialCategoryId,
  });

  static const packSizePresets = [
    '50g',
    '100g',
    '250g',
    '500g',
    '1kg',
    '200ml',
    '500ml',
    '1L',
  ];

  static final _trailingSizeRegex = RegExp(
    r'\s+\d+(?:\.\d+)?\s*(?:g|kg|ml|l)$',
    caseSensitive: false,
  );

  /// Appends [size] to [currentName], or replaces an existing trailing pack
  /// size (e.g. `Wijaya Chili 50g` + `100g` -> `Wijaya Chili 100g`).
  static String applyPackSize(String currentName, String size) {
    final trimmed = currentName.trim();
    if (trimmed.isEmpty) return size;
    final base = trimmed.replaceFirst(_trailingSizeRegex, '').trim();
    if (base.isEmpty) return size;
    return '$base $size';
  }

  /// Suggests the next pack size name when tapping "Save & Add Next Size".
  /// Follows `50g -> 100g -> 250g -> 500g -> 1kg` and `200ml -> 500ml -> 1L`.
  static String suggestNextPackSize(String currentName) {
    final trimmed = currentName.trim();
    if (trimmed.isEmpty) return '';

    final match = _trailingSizeRegex.firstMatch(trimmed);
    if (match == null) return trimmed;

    final base = trimmed.substring(0, match.start).trim();
    if (base.isEmpty) return trimmed;

    final rawSize =
        match.group(0)!.trim().replaceAll(' ', '').toLowerCase();

    const nextMap = {
      '25g': '50g',
      '50g': '100g',
      '100g': '250g',
      '250g': '500g',
      '500g': '1kg',
      '200ml': '500ml',
      '500ml': '1L',
    };

    final nextSize = nextMap[rawSize];
    return nextSize != null ? '$base $nextSize' : base;
  }

  @override
  ConsumerState<AddEditProductScreen> createState() =>
      _AddEditProductScreenState();
}

class _AddEditProductScreenState extends ConsumerState<AddEditProductScreen> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameCtrl;
  late final TextEditingController _barcodeCtrl;
  late final TextEditingController _costCtrl;
  late final TextEditingController _priceCtrl;
  late final TextEditingController _stockCtrl;
  late final TextEditingController _lowStockCtrl;
  late String _selectedUnit;
  String? _selectedCategoryId;
  bool _isSaving = false;
  int _batchAddedCount = 0;

  static const _units = [
    ('pcs', 'Pieces (pcs)'),
    ('kg', 'Kilogram (kg)'),
    ('g', 'Gram (g)'),
    ('l', 'Litre (l)'),
  ];

  String _cleanNum(double? v, {String fallback = ''}) {
    if (v == null) return fallback;
    return v == v.roundToDouble() ? v.toStringAsFixed(0) : v.toString();
  }

  @override
  void initState() {
    super.initState();
    final p = widget.existingProduct;
    _nameCtrl = TextEditingController(text: p?.name ?? '');
    _barcodeCtrl = TextEditingController(
      text: p?.barcode ?? widget.initialBarcode ?? '',
    );
    _costCtrl =
        TextEditingController(text: _cleanNum(p?.costPrice, fallback: '0'));
    _priceCtrl = TextEditingController(text: _cleanNum(p?.sellingPrice));
    _stockCtrl =
        TextEditingController(text: _cleanNum(p?.stockQty, fallback: '0'));
    _lowStockCtrl =
        TextEditingController(text: _cleanNum(p?.lowStockAlert, fallback: '5'));
    _selectedUnit = p?.unit ?? 'pcs';
    _selectedCategoryId = p?.categoryId ?? widget.initialCategoryId;
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _barcodeCtrl.dispose();
    _costCtrl.dispose();
    _priceCtrl.dispose();
    _stockCtrl.dispose();
    _lowStockCtrl.dispose();
    super.dispose();
  }

  String? _validateNonNegativeNumber(String? value, String label) {
    final trimmed = value?.trim() ?? '';
    if (trimmed.isEmpty) return null;
    final parsed = double.tryParse(trimmed);
    if (parsed == null || parsed < 0) {
      return 'වලංගු $label අගයක් දාන්න (≥ 0)';
    }
    return null;
  }

  Future<void> _scanBarcodeForProduct() async {
    final code = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => const BarcodeScannerSheet(),
    );

    if (code != null && code.isNotEmpty) {
      setState(() {
        _barcodeCtrl.text = code;
      });
    }
  }

  Future<void> _addCategoryInline() async {
    final created = await CategoryActions.showAddCategoryDialog(context, ref);
    if (created != null && mounted) {
      setState(() => _selectedCategoryId = created.id);
    }
  }

  void _applyPackSize(String size) {
    final updated = AddEditProductScreen.applyPackSize(_nameCtrl.text, size);
    setState(() {
      _nameCtrl.text = updated;
      _nameCtrl.selection = TextSelection.fromPosition(
        TextPosition(offset: updated.length),
      );
    });
  }

  Future<void> _saveProduct({bool addNextSize = false}) async {
    if (!_formKey.currentState!.validate() || _isSaving) return;

    setState(() => _isSaving = true);
    try {
      final db = ref.read(appDatabaseProvider);
      final isEdit = widget.existingProduct != null && !addNextSize;
      final id = isEdit ? widget.existingProduct!.id : const Uuid().v4();
      final savedName = _nameCtrl.text.trim();
      final barcode = _barcodeCtrl.text.trim();

      if (barcode.isNotEmpty) {
        final duplicate = await db.productsDao.getByBarcode(barcode);
        if (duplicate != null && duplicate.id != id) {
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                backgroundColor: AppTheme.dangerFg,
                duration: const Duration(seconds: 4),
                content: Text(
                  'මේ Barcode එක ($barcode) දැනටමත් "${duplicate.name}" සඳහා භාවිතා කරලා තියෙනවා!',
                ),
                action: SnackBarAction(
                  label: 'Open',
                  textColor: Colors.white,
                  onPressed: () {
                    Navigator.pushReplacement(
                      context,
                      MaterialPageRoute(
                        builder: (_) =>
                            AddEditProductScreen(existingProduct: duplicate),
                      ),
                    );
                  },
                ),
              ),
            );
          }
          return;
        }
      }

      final costVal = _costCtrl.text.trim().isEmpty
          ? 0.0
          : double.parse(_costCtrl.text.trim());
      final priceVal = double.parse(_priceCtrl.text.trim());
      final stockVal = _stockCtrl.text.trim().isEmpty
          ? 0.0
          : double.parse(_stockCtrl.text.trim());
      final lowStockVal = _lowStockCtrl.text.trim().isEmpty
          ? 5.0
          : double.parse(_lowStockCtrl.text.trim());

      await db.productsDao.upsertProduct(
        ProductsCompanion(
          id: drift.Value(id),
          categoryId: drift.Value(_selectedCategoryId),
          name: drift.Value(savedName),
          barcode: drift.Value(barcode.isEmpty ? null : barcode),
          unit: drift.Value(_selectedUnit),
          costPrice: drift.Value(costVal),
          sellingPrice: drift.Value(priceVal),
          stockQty: drift.Value(stockVal),
          lowStockAlert: drift.Value(lowStockVal),
          updatedAt: drift.Value(DateTime.now()),
          isSynced: const drift.Value(false),
        ),
      );

      ref.invalidate(dailyReportProvider);
      ref.invalidate(syncStatusProvider);

      if (!mounted) return;

      if (addNextSize) {
        final suggestedName =
            AddEditProductScreen.suggestNextPackSize(savedName);
        setState(() {
          _batchAddedCount++;
          _nameCtrl.text = suggestedName;
          _nameCtrl.selection = TextSelection.fromPosition(
            TextPosition(offset: suggestedName.length),
          );
          _barcodeCtrl.clear();
          _costCtrl.text = '0';
          _priceCtrl.clear();
          _stockCtrl.text = '0';
        });
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: AppTheme.primaryGreen,
            content: Text(
              '"$savedName" save කළා! දැන් ඊළඟ පැකට් size එක add කරන්න.',
            ),
          ),
        );
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: AppTheme.primaryGreen,
            content: Text(
              widget.existingProduct != null
                  ? 'භාණ්ඩය update කරන ලදී.'
                  : 'නව භාණ්ඩය save කරන ලදී.',
            ),
          ),
        );
        Navigator.pop(context);
      }
    } catch (e) {
      if (mounted) {
        final msg = e.toString().contains('UNIQUE constraint failed')
            ? 'මේ Barcode එක දැනටමත් වෙනත් භාණ්ඩයකට භාවිතා කරලා තියෙනවා!'
            : 'Save කරන්න බැරි වුණා: $e';
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: AppTheme.dangerFg,
            content: Text(msg),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = ref.watch(appStringsProvider);
    final isEdit = widget.existingProduct != null;
    final categoriesAsync = ref.watch(categoriesListProvider);
    final categories = categoriesAsync.asData?.value ?? const <Category>[];

    final cost = double.tryParse(_costCtrl.text.trim()) ?? 0.0;
    final price = double.tryParse(_priceCtrl.text.trim()) ?? 0.0;
    final hasPrice = price > 0;
    final profit = price - cost;
    final marginPct = price > 0 ? (profit / price) * 100 : 0.0;

    final screenTitle = isEdit
        ? s.t('Edit Product', 'භාණ්ඩය සංස්කරණය')
        : s.t('Add Product', 'නව භාණ්ඩයක්');

    return OwnerLockGate(
      screenTitle: screenTitle,
      lockedDescription: s.t(
        'Adding or editing products and viewing cost prices requires Owner PIN in Cashier Mode.',
        'Cashier Mode හිදී භාණ්ඩ එකතු/සංස්කරණය කිරීමට සහ ගත්ත මිල බැලීමට Owner PIN එක අවශ්‍යයි.',
      ),
      child: Scaffold(
        appBar: AppBar(
          title: Text(screenTitle),
        actions: [
          if (_batchAddedCount > 0)
            Padding(
              padding: const EdgeInsets.only(right: 12),
              child: Center(
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: AppTheme.primaryLight,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    '+$_batchAddedCount Saved',
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: AppTheme.primaryDark,
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
          children: [
            // Section 1: Basic Info
            _FormSectionCard(
              title: s.t('Basic Information', 'මූලික තොරතුරු'),
              icon: Icons.inventory_2_outlined,
              children: [
                TextFormField(
                  controller: _nameCtrl,
                  textCapitalization: TextCapitalization.words,
                  decoration: InputDecoration(
                    labelText: s.t('Product Name', 'භාණ්ඩයේ නම'),
                    hintText: s.t(
                      'e.g., Wijaya Chili Powder 100g, Samba Rice',
                      'උදා: Wijaya මිරිස්කුඩු 100g, සම්බා හාල්',
                    ),
                    prefixIcon: const Icon(Icons.label_outline_rounded),
                  ),
                  validator: (v) => (v == null || v.trim().isEmpty)
                      ? s.t('Enter product name', 'භාණ්ඩයේ නම ඇතුළත් කරන්න')
                      : null,
                  onChanged: (_) => setState(() {}),
                ),
                if (_selectedUnit == 'pcs') ...[
                  const SizedBox(height: 10),
                  Text(
                    s.t(
                      'Quick Pack Size (tap to add to name)',
                      'පැකට් ප්‍රමාණය නමට ඉක්මනින් එකතු කරන්න',
                    ),
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: AppTheme.textSecondary,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: AddEditProductScreen.packSizePresets.map((size) {
                      final trimmed = _nameCtrl.text.trim().toLowerCase();
                      final isSelected = trimmed.endsWith(' ${size.toLowerCase()}');
                      return ChoiceChip(
                        label: Text(size),
                        selected: isSelected,
                        showCheckmark: false,
                        visualDensity: VisualDensity.compact,
                        selectedColor: AppTheme.primaryGreen,
                        labelStyle: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: isSelected
                              ? Colors.white
                              : AppTheme.textPrimary,
                        ),
                        onSelected: (_) => _applyPackSize(size),
                      );
                    }).toList(),
                  ),
                ],
                const SizedBox(height: 14),
                TextFormField(
                  controller: _barcodeCtrl,
                  decoration: InputDecoration(
                    labelText: _selectedUnit == 'pcs'
                        ? 'Barcode (Optional)'
                        : 'Barcode / Scale PLU Code (Optional)',
                    hintText: _selectedUnit == 'pcs'
                        ? 'Scan or type barcode'
                        : 'e.g., 00101 (Scale PLU) or scan barcode',
                    prefixIcon: const Icon(Icons.qr_code_2_rounded),
                    suffixIcon: IconButton(
                      icon: const Icon(
                        Icons.qr_code_scanner_rounded,
                        color: AppTheme.primaryGreen,
                      ),
                      tooltip: 'Scan Barcode',
                      onPressed: _scanBarcodeForProduct,
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  s.t('Selling Unit', 'විකුණන ඒකකය'),
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: AppTheme.textSecondary,
                  ),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: _units.map((u) {
                    final selected = _selectedUnit == u.$1;
                    return ChoiceChip(
                      label: Text(u.$2),
                      selected: selected,
                      showCheckmark: false,
                      selectedColor: AppTheme.primaryGreen,
                      labelStyle: TextStyle(
                        fontWeight: FontWeight.w600,
                        color: selected ? Colors.white : AppTheme.textPrimary,
                      ),
                      onSelected: (_) => setState(() => _selectedUnit = u.$1),
                    );
                  }).toList(),
                ),
                const SizedBox(height: 16),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      s.t('Category', 'වර්ගය (Category)'),
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: AppTheme.textSecondary,
                      ),
                    ),
                    TextButton.icon(
                      onPressed: _addCategoryInline,
                      style: TextButton.styleFrom(
                        visualDensity: VisualDensity.compact,
                        padding: const EdgeInsets.symmetric(horizontal: 8),
                      ),
                      icon: const Icon(Icons.add_rounded, size: 16),
                      label: Text(s.t('New Category', 'නව Category')),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  children: [
                    ChoiceChip(
                      label: const Text('None'),
                      selected: _selectedCategoryId == null,
                      showCheckmark: false,
                      visualDensity: VisualDensity.compact,
                      selectedColor: AppTheme.primaryGreen,
                      labelStyle: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                        color: _selectedCategoryId == null
                            ? Colors.white
                            : AppTheme.textPrimary,
                      ),
                      onSelected: (_) =>
                          setState(() => _selectedCategoryId = null),
                    ),
                    ...categories.map((cat) {
                      final selected = _selectedCategoryId == cat.id;
                      return ChoiceChip(
                        label: Text(cat.name),
                        selected: selected,
                        showCheckmark: false,
                        visualDensity: VisualDensity.compact,
                        selectedColor: AppTheme.primaryGreen,
                        labelStyle: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                          color: selected ? Colors.white : AppTheme.textPrimary,
                        ),
                        onSelected: (_) =>
                            setState(() => _selectedCategoryId = cat.id),
                      );
                    }),
                  ],
                ),
              ],
            ),

            const SizedBox(height: 14),

            // Section 2: Pricing
            _FormSectionCard(
              title: 'Pricing & Margin',
              icon: Icons.payments_outlined,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: TextFormField(
                        controller: _costCtrl,
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        decoration: const InputDecoration(
                          labelText: 'Cost Price (Rs.)',
                          prefixText: 'Rs. ',
                        ),
                        validator: (v) =>
                            _validateNonNegativeNumber(v, 'Cost Price'),
                        onChanged: (_) => setState(() {}),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: TextFormField(
                        controller: _priceCtrl,
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        decoration: const InputDecoration(
                          labelText: 'Selling Price (Rs.)',
                          prefixText: 'Rs. ',
                        ),
                        validator: (v) {
                          final parsed = double.tryParse(v?.trim() ?? '');
                          if (parsed == null || parsed <= 0) {
                            return 'වලංගු මිලක් දාන්න';
                          }
                          return null;
                        },
                        onChanged: (_) => setState(() {}),
                      ),
                    ),
                  ],
                ),
                if (hasPrice) ...[
                  const SizedBox(height: 12),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 10,
                    ),
                    decoration: BoxDecoration(
                      color: profit >= 0
                          ? AppTheme.primaryLight
                          : AppTheme.dangerBg,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Row(
                          children: [
                            Icon(
                              profit >= 0
                                  ? Icons.trending_up_rounded
                                  : Icons.trending_down_rounded,
                              size: 18,
                              color: profit >= 0
                                  ? AppTheme.primaryGreen
                                  : AppTheme.dangerFg,
                            ),
                            const SizedBox(width: 8),
                            Text(
                              'Est. Profit / $_selectedUnit',
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                                color: profit >= 0
                                    ? AppTheme.primaryDark
                                    : AppTheme.dangerFg,
                              ),
                            ),
                          ],
                        ),
                        Text(
                          '${CurrencyFormatter.format(profit)} (${marginPct.toStringAsFixed(1)}%)',
                          style: TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w800,
                            color: profit >= 0
                                ? AppTheme.primaryDark
                                : AppTheme.dangerFg,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ],
            ),

            const SizedBox(height: 14),

            // Section 3: Inventory
            _FormSectionCard(
              title: 'Inventory & Alerts',
              icon: Icons.warehouse_outlined,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: TextFormField(
                        controller: _stockCtrl,
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        decoration: InputDecoration(
                          labelText: 'Current Stock',
                          suffixText: _selectedUnit,
                        ),
                        validator: (v) =>
                            _validateNonNegativeNumber(v, 'Stock'),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: TextFormField(
                        controller: _lowStockCtrl,
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        decoration: InputDecoration(
                          labelText: 'Low Stock Alert',
                          suffixText: _selectedUnit,
                        ),
                        validator: (v) =>
                            _validateNonNegativeNumber(v, 'Low Stock'),
                      ),
                    ),
                  ],
                ),
              ],
            ),

            const SizedBox(height: 22),

            PrimaryButton(
              label: isEdit
                  ? s.t('Update Product', 'භාණ්ඩය Update කරන්න')
                  : s.t('Save Product', 'භාණ්ඩය Save කරන්න'),
              icon: isEdit ? Icons.save_rounded : Icons.check_circle_outline,
              isLoading: _isSaving,
              onPressed: () => _saveProduct(addNextSize: false),
            ),

            if (!isEdit && _selectedUnit == 'pcs') ...[
              const SizedBox(height: 10),
              SizedBox(
                height: 48,
                child: OutlinedButton.icon(
                  onPressed: _isSaving
                      ? null
                      : () => _saveProduct(addNextSize: true),
                  icon: const Icon(Icons.playlist_add_rounded, size: 20),
                  label: Text(
                    s.t(
                      'Save & Add Next Pack Size',
                      'Save කර ඊළඟ පැකට් Size එක Add කරන්න',
                    ),
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
      ),
    );
  }
}

class _FormSectionCard extends StatelessWidget {
  final String title;
  final IconData icon;
  final List<Widget> children;

  const _FormSectionCard({
    required this.title,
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
                Icon(icon, size: 19, color: AppTheme.primaryGreen),
                const SizedBox(width: 8),
                Text(
                  title,
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: AppTheme.textPrimary,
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
