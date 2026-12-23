import 'package:drift/drift.dart' as drift;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';
import '../../../core/database/app_database.dart';
import '../../../core/database/database_provider.dart';
import '../../../core/services/sync_service.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/currency_formatter.dart';
import '../../../shared/widgets/primary_button.dart';
import '../../billing/presentation/barcode_scanner_sheet.dart';
import '../../reports/providers/reports_provider.dart';

class AddEditProductScreen extends ConsumerStatefulWidget {
  final Product? existingProduct;

  const AddEditProductScreen({super.key, this.existingProduct});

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
  bool _isSaving = false;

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
    _barcodeCtrl = TextEditingController(text: p?.barcode ?? '');
    _costCtrl = TextEditingController(text: _cleanNum(p?.costPrice, fallback: '0'));
    _priceCtrl = TextEditingController(text: _cleanNum(p?.sellingPrice));
    _stockCtrl = TextEditingController(text: _cleanNum(p?.stockQty, fallback: '0'));
    _lowStockCtrl =
        TextEditingController(text: _cleanNum(p?.lowStockAlert, fallback: '5'));
    _selectedUnit = p?.unit ?? 'pcs';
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

  Future<void> _saveProduct() async {
    if (!_formKey.currentState!.validate() || _isSaving) return;

    setState(() => _isSaving = true);
    try {
      final db = ref.read(appDatabaseProvider);
      final id = widget.existingProduct?.id ?? const Uuid().v4();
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

      await db.productsDao.upsertProduct(
        ProductsCompanion(
          id: drift.Value(id),
          name: drift.Value(_nameCtrl.text.trim()),
          barcode: drift.Value(barcode.isEmpty ? null : barcode),
          unit: drift.Value(_selectedUnit),
          costPrice: drift.Value(double.tryParse(_costCtrl.text.trim()) ?? 0.0),
          sellingPrice: drift.Value(double.parse(_priceCtrl.text.trim())),
          stockQty: drift.Value(double.tryParse(_stockCtrl.text.trim()) ?? 0.0),
          lowStockAlert:
              drift.Value(double.tryParse(_lowStockCtrl.text.trim()) ?? 5.0),
          updatedAt: drift.Value(DateTime.now()),
          isSynced: const drift.Value(false),
        ),
      );

      ref.invalidate(dailyReportProvider);
      ref.invalidate(syncStatusProvider);

      if (mounted) {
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
    final isEdit = widget.existingProduct != null;
    final cost = double.tryParse(_costCtrl.text.trim()) ?? 0.0;
    final price = double.tryParse(_priceCtrl.text.trim()) ?? 0.0;
    final hasPrice = price > 0;
    final profit = price - cost;
    final marginPct = price > 0 ? (profit / price) * 100 : 0.0;

    return Scaffold(
      appBar: AppBar(
        title: Text(isEdit ? 'Edit Product' : 'Add Product (නව භාණ්ඩයක්)'),
      ),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
          children: [
            // Section 1: Basic Info
            _FormSectionCard(
              title: 'Basic Information',
              icon: Icons.inventory_2_outlined,
              children: [
                TextFormField(
                  controller: _nameCtrl,
                  textCapitalization: TextCapitalization.words,
                  decoration: const InputDecoration(
                    labelText: 'Product Name (භාණ්ඩයේ නම)',
                    hintText: 'e.g., Samba Rice, Sugar, Sunlight Soap',
                    prefixIcon: Icon(Icons.label_outline_rounded),
                  ),
                  validator: (v) => (v == null || v.trim().isEmpty)
                      ? 'භාණ්ඩයේ නම ඇතුළත් කරන්න'
                      : null,
                ),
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
                const Text(
                  'Selling Unit (ඒකකය)',
                  style: TextStyle(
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
                      ),
                    ),
                  ],
                ),
              ],
            ),

            const SizedBox(height: 22),

            PrimaryButton(
              label: isEdit ? 'Update Product' : 'Save Product',
              icon: isEdit ? Icons.save_rounded : Icons.check_circle_outline,
              isLoading: _isSaving,
              onPressed: _saveProduct,
            ),
          ],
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
