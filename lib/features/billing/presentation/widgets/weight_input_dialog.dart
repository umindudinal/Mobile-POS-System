import 'package:flutter/material.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/currency_formatter.dart';

class WeightInputDialog extends StatefulWidget {
  final String productName;
  final String unit;
  final double unitPrice;
  final double? initialQty;
  final double? maxQty;

  const WeightInputDialog({
    super.key,
    required this.productName,
    required this.unit,
    required this.unitPrice,
    this.initialQty,
    this.maxQty,
  });

  @override
  State<WeightInputDialog> createState() => _WeightInputDialogState();
}

class _WeightInputDialogState extends State<WeightInputDialog> {
  late final TextEditingController _qtyCtrl;

  List<double> get _presets {
    switch (widget.unit.toLowerCase()) {
      case 'g':
        return const [100, 250, 500, 750, 1000];
      case 'kg':
      case 'l':
        return const [0.25, 0.5, 1.0, 1.5, 2.0, 5.0];
      default:
        return const [0.25, 0.5, 1.0, 2.0];
    }
  }

  String _formatQty(double v) {
    if (v == v.roundToDouble()) return v.toStringAsFixed(0);
    return double.parse(v.toStringAsFixed(3)).toString();
  }

  @override
  void initState() {
    super.initState();
    var defaultQty =
        widget.initialQty ?? (widget.unit.toLowerCase() == 'g' ? 250.0 : 1.0);
    if (widget.maxQty != null && defaultQty > widget.maxQty!) {
      defaultQty = widget.maxQty!;
    }
    _qtyCtrl = TextEditingController(
      text: defaultQty > 0 ? _formatQty(defaultQty) : '',
    );
  }

  @override
  void dispose() {
    _qtyCtrl.dispose();
    super.dispose();
  }

  void _setPreset(double val) {
    setState(() {
      _qtyCtrl.text = _formatQty(val);
      _qtyCtrl.selection = TextSelection.fromPosition(
        TextPosition(offset: _qtyCtrl.text.length),
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final qty = double.tryParse(_qtyCtrl.text.trim()) ?? 0.0;
    final total = qty * widget.unitPrice;
    final maxQty = widget.maxQty;
    final exceedsStock = maxQty != null && qty > maxQty + 1e-9;
    final canSubmit = qty > 0 && !exceedsStock;

    return AlertDialog(
      titlePadding: const EdgeInsets.fromLTRB(20, 20, 20, 8),
      contentPadding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
      actionsPadding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
      title: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            widget.productName,
            style: const TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w700,
              color: AppTheme.textPrimary,
            ),
          ),
          const SizedBox(height: 6),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: [
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: AppTheme.primaryLight,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  '${CurrencyFormatter.format(widget.unitPrice)} / ${widget.unit}',
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: AppTheme.primaryGreen,
                  ),
                ),
              ),
              if (maxQty != null)
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: AppTheme.warningBg,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    'Max: ${_formatQty(maxQty)} ${widget.unit}',
                    style: const TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                      color: AppTheme.warningFg,
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const SizedBox(height: 8),
            TextField(
              controller: _qtyCtrl,
              autofocus: true,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.w700,
                fontFeatures: [FontFeature.tabularFigures()],
              ),
              keyboardType:
                  const TextInputType.numberWithOptions(decimal: true),
              decoration: InputDecoration(
                labelText: 'Quantity (${widget.unit})',
                suffixText: widget.unit,
                errorText: exceedsStock
                    ? 'Stock එකේ ඇත්තේ ${_formatQty(maxQty)} ${widget.unit} පමණයි'
                    : null,
                suffixStyle: const TextStyle(
                  fontWeight: FontWeight.w700,
                  color: AppTheme.textSecondary,
                ),
                suffixIcon: _qtyCtrl.text.isNotEmpty
                    ? IconButton(
                        icon: const Icon(Icons.close, size: 18),
                        onPressed: () {
                          _qtyCtrl.clear();
                          setState(() {});
                        },
                      )
                    : null,
              ),
              onChanged: (_) => setState(() {}),
            ),
            const SizedBox(height: 12),
            const Text(
              'Quick Select',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: AppTheme.textSecondary,
              ),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: [
                ..._presets.map((val) {
                  final disabled = maxQty != null && val > maxQty + 1e-9;
                  final isSelected = !disabled && (qty - val).abs() < 0.0001;
                  return ChoiceChip(
                    label: Text('${_formatQty(val)} ${widget.unit}'),
                    selected: isSelected,
                    onSelected: disabled ? null : (_) => _setPreset(val),
                    showCheckmark: false,
                    visualDensity: VisualDensity.compact,
                    selectedColor: AppTheme.primaryGreen,
                    labelStyle: TextStyle(
                      fontWeight: FontWeight.w600,
                      color: disabled
                          ? Colors.grey.shade400
                          : isSelected
                              ? Colors.white
                              : AppTheme.textPrimary,
                    ),
                  );
                }),
                if (maxQty != null && maxQty > 0)
                  ActionChip(
                    label: Text('Max (${_formatQty(maxQty)})'),
                    visualDensity: VisualDensity.compact,
                    onPressed: () => _setPreset(maxQty),
                  ),
              ],
            ),
            const SizedBox(height: 14),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              decoration: BoxDecoration(
                color: exceedsStock ? AppTheme.dangerBg : AppTheme.primaryLight,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: (exceedsStock
                          ? AppTheme.dangerFg
                          : AppTheme.primaryGreen)
                      .withValues(alpha: 0.25),
                ),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Line Total',
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: exceedsStock
                          ? AppTheme.dangerFg
                          : AppTheme.textSecondary,
                    ),
                  ),
                  Flexible(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        CurrencyFormatter.format(total),
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                          color: exceedsStock
                              ? AppTheme.dangerFg
                              : AppTheme.primaryDark,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
      actions: [
        Row(
          children: [
            Expanded(
              child: OutlinedButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('Cancel'),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              flex: 2,
              child: FilledButton.icon(
                onPressed: canSubmit ? () => Navigator.pop(context, qty) : null,
                icon: const Icon(Icons.add_shopping_cart_rounded, size: 18),
                label: Text(
                  widget.initialQty != null ? 'Update' : 'Add to Cart',
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }
}
