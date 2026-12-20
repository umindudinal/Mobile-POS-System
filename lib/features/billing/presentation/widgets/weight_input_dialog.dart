import 'package:flutter/material.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/currency_formatter.dart';

class WeightInputDialog extends StatefulWidget {
  final String productName;
  final String unit;
  final double unitPrice;
  final double? initialQty;

  const WeightInputDialog({
    super.key,
    required this.productName,
    required this.unit,
    required this.unitPrice,
    this.initialQty,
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
    return v == v.roundToDouble() ? v.toStringAsFixed(0) : v.toString();
  }

  @override
  void initState() {
    super.initState();
    final defaultQty = widget.initialQty ??
        (widget.unit.toLowerCase() == 'g' ? 250.0 : 1.0);
    _qtyCtrl = TextEditingController(text: _formatQty(defaultQty));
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
          const SizedBox(height: 4),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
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
              children: _presets.map((val) {
                final isSelected = (qty - val).abs() < 0.0001;
                return ChoiceChip(
                  label: Text('${_formatQty(val)} ${widget.unit}'),
                  selected: isSelected,
                  onSelected: (_) => _setPreset(val),
                  showCheckmark: false,
                  visualDensity: VisualDensity.compact,
                  selectedColor: AppTheme.primaryGreen,
                  labelStyle: TextStyle(
                    fontWeight: FontWeight.w600,
                    color: isSelected ? Colors.white : AppTheme.textPrimary,
                  ),
                );
              }).toList(),
            ),
            const SizedBox(height: 14),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              decoration: BoxDecoration(
                color: AppTheme.primaryLight,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: AppTheme.primaryGreen.withValues(alpha: 0.25),
                ),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text(
                    'Line Total',
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: AppTheme.textSecondary,
                    ),
                  ),
                  Flexible(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        CurrencyFormatter.format(total),
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                          color: AppTheme.primaryDark,
                          fontFeatures: [FontFeature.tabularFigures()],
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
                onPressed: qty > 0 ? () => Navigator.pop(context, qty) : null,
                icon: const Icon(Icons.add_shopping_cart_rounded, size: 18),
                label: Text(widget.initialQty != null ? 'Update' : 'Add to Cart'),
              ),
            ),
          ],
        ),
      ],
    );
  }
}
