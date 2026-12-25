import 'package:flutter/material.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/currency_formatter.dart';

enum _WeightDialogMode { weight, amount }

class WeightInputDialog extends StatefulWidget {
  final String productName;
  final String unit;
  final double unitPrice;
  final double? initialQty;
  final double? maxQty;
  final bool isSinhala;

  const WeightInputDialog({
    super.key,
    required this.productName,
    required this.unit,
    required this.unitPrice,
    this.initialQty,
    this.maxQty,
    this.isSinhala = false,
  });

  @override
  State<WeightInputDialog> createState() => _WeightInputDialogState();
}

class _WeightInputDialogState extends State<WeightInputDialog> {
  late final TextEditingController _inputCtrl;
  _WeightDialogMode _mode = _WeightDialogMode.weight;

  static const _amountPresets = [50.0, 100.0, 200.0, 250.0, 500.0, 1000.0];

  List<double> get _weightPresets {
    switch (widget.unit.toLowerCase()) {
      case 'g':
        return const [25, 50, 100, 250, 500, 1000];
      case 'kg':
        return const [0.05, 0.1, 0.25, 0.5, 1.0, 2.0];
      case 'l':
        return const [0.25, 0.5, 1.0, 2.0, 5.0];
      default:
        return const [0.25, 0.5, 1.0, 2.0];
    }
  }

  String _formatPresetLabel(double val) {
    final unit = widget.unit.toLowerCase();
    if (unit == 'kg' && val < 1.0) {
      return '${(val * 1000).round()}g';
    }
    if (unit == 'g' && val >= 1000 && val % 1000 == 0) {
      return '${(val / 1000).round()} kg';
    }
    if (unit == 'l' && val < 1.0) {
      return '${(val * 1000).round()}ml';
    }
    return '${_formatQty(val)} ${widget.unit}';
  }

  double _safeMaxAmount(double maxAmount) {
    return (maxAmount * 100).floorToDouble() / 100.0;
  }

  String _formatQty(double v) {
    if (v == v.roundToDouble()) return v.toStringAsFixed(0);
    return double.parse(v.toStringAsFixed(3)).toString();
  }

  String _formatAmount(double v) {
    if (v == v.roundToDouble()) return v.toStringAsFixed(0);
    return v.toStringAsFixed(2);
  }

  double get _currentQty {
    final entered = double.tryParse(_inputCtrl.text.trim()) ?? 0.0;
    if (entered <= 0) return 0.0;
    if (_mode == _WeightDialogMode.weight) {
      return entered;
    }
    if (widget.unitPrice <= 0) return 0.0;
    return entered / widget.unitPrice;
  }

  double get _currentTotal {
    if (_mode == _WeightDialogMode.amount) {
      return double.tryParse(_inputCtrl.text.trim()) ?? 0.0;
    }
    return _currentQty * widget.unitPrice;
  }

  @override
  void initState() {
    super.initState();
    var defaultQty =
        widget.initialQty ?? (widget.unit.toLowerCase() == 'g' ? 250.0 : 1.0);
    if (widget.maxQty != null && defaultQty > widget.maxQty!) {
      defaultQty = widget.maxQty!;
    }
    _inputCtrl = TextEditingController(
      text: defaultQty > 0 ? _formatQty(defaultQty) : '',
    );
  }

  @override
  void dispose() {
    _inputCtrl.dispose();
    super.dispose();
  }

  void _setMode(_WeightDialogMode nextMode) {
    if (nextMode == _mode) return;
    final prevQty = _currentQty;
    setState(() {
      _mode = nextMode;
      if (prevQty > 0) {
        if (nextMode == _WeightDialogMode.amount) {
          final rs = prevQty * widget.unitPrice;
          _inputCtrl.text = _formatAmount(rs);
        } else {
          _inputCtrl.text = _formatQty(prevQty);
        }
      } else {
        _inputCtrl.clear();
      }
      _inputCtrl.selection = TextSelection.fromPosition(
        TextPosition(offset: _inputCtrl.text.length),
      );
    });
  }

  void _setValue(String text) {
    setState(() {
      _inputCtrl.text = text;
      _inputCtrl.selection = TextSelection.fromPosition(
        TextPosition(offset: _inputCtrl.text.length),
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final qty = _currentQty;
    final total = _currentTotal;
    final maxQty = widget.maxQty;
    final maxAmount =
        (maxQty != null && widget.unitPrice > 0) ? maxQty * widget.unitPrice : null;
    final exceedsStock = maxQty != null && qty > maxQty + 1e-9;
    final canSubmit = qty > 0 && !exceedsStock;
    final isAmountMode = _mode == _WeightDialogMode.amount;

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
            if (widget.unitPrice > 0) ...[
              const SizedBox(height: 4),
              SegmentedButton<_WeightDialogMode>(
                segments: [
                  ButtonSegment(
                    value: _WeightDialogMode.weight,
                    label: Text(
                      widget.isSinhala
                          ? 'බර (${widget.unit})'
                          : 'Weight (${widget.unit})',
                    ),
                    icon: const Icon(Icons.scale_rounded, size: 16),
                  ),
                  ButtonSegment(
                    value: _WeightDialogMode.amount,
                    label: Text(
                      widget.isSinhala ? 'මුදල (Rs.)' : 'Amount (Rs.)',
                    ),
                    icon: const Icon(Icons.payments_outlined, size: 16),
                  ),
                ],
                selected: {_mode},
                showSelectedIcon: false,
                onSelectionChanged: (sel) => _setMode(sel.first),
              ),
              const SizedBox(height: 12),
            ] else
              const SizedBox(height: 8),

            TextField(
              controller: _inputCtrl,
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
                labelText: isAmountMode
                    ? (widget.isSinhala
                        ? 'මුදල (රුපියල් ගාණ)'
                        : 'Amount (Rs.)')
                    : (widget.isSinhala
                        ? 'ප්‍රමාණය (${widget.unit})'
                        : 'Quantity (${widget.unit})'),
                prefixText: isAmountMode ? 'Rs. ' : null,
                suffixText: isAmountMode ? null : widget.unit,
                errorMaxLines: 2,
                errorText: exceedsStock
                    ? (isAmountMode && maxAmount != null
                        ? (widget.isSinhala
                            ? 'Stock ඇත්තේ ${_formatQty(maxQty)} ${widget.unit} (උපරිම ${CurrencyFormatter.format(maxAmount)}) පමණයි'
                            : 'Only ${_formatQty(maxQty)} ${widget.unit} in stock (Max ${CurrencyFormatter.format(maxAmount)})')
                        : (widget.isSinhala
                            ? 'Stock එකේ ඇත්තේ ${_formatQty(maxQty)} ${widget.unit} පමණයි'
                            : 'Only ${_formatQty(maxQty)} ${widget.unit} in stock'))
                    : null,
                suffixStyle: const TextStyle(
                  fontWeight: FontWeight.w700,
                  color: AppTheme.textSecondary,
                ),
                suffixIcon: _inputCtrl.text.isNotEmpty
                    ? IconButton(
                        icon: const Icon(Icons.close, size: 18),
                        onPressed: () {
                          _inputCtrl.clear();
                          setState(() {});
                        },
                      )
                    : null,
              ),
              onChanged: (_) => setState(() {}),
            ),
            const SizedBox(height: 12),
            Text(
              isAmountMode ? 'Quick Amount (Rs.)' : 'Quick Select',
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: AppTheme.textSecondary,
              ),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: isAmountMode
                  ? [
                      ..._amountPresets.map((rs) {
                        final neededQty =
                            widget.unitPrice > 0 ? rs / widget.unitPrice : 0.0;
                        final disabled =
                            maxQty != null && neededQty > maxQty + 1e-9;
                        final isSelected =
                            !disabled && (total - rs).abs() < 0.01;
                        return ChoiceChip(
                          label: Text('Rs. ${_formatAmount(rs)}'),
                          selected: isSelected,
                          onSelected: disabled
                              ? null
                              : (_) => _setValue(_formatAmount(rs)),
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
                      if (maxAmount != null && maxAmount > 0)
                        ActionChip(
                          label: Text(
                            'Max (${_formatAmount(_safeMaxAmount(maxAmount))})',
                          ),
                          visualDensity: VisualDensity.compact,
                          onPressed: () => _setValue(
                            _formatAmount(_safeMaxAmount(maxAmount)),
                          ),
                        ),
                    ]
                  : [
                      ..._weightPresets.map((val) {
                        final disabled = maxQty != null && val > maxQty + 1e-9;
                        final isSelected =
                            !disabled && (qty - val).abs() < 0.0001;
                        return ChoiceChip(
                          label: Text(_formatPresetLabel(val)),
                          selected: isSelected,
                          onSelected: disabled
                              ? null
                              : (_) => _setValue(_formatQty(val)),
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
                          onPressed: () => _setValue(_formatQty(maxQty)),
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
              child: Column(
                children: [
                  if (isAmountMode) ...[
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          'Calculated Weight',
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                            color: exceedsStock
                                ? AppTheme.dangerFg
                                : AppTheme.textSecondary,
                          ),
                        ),
                        Text(
                          '${_formatQty(qty)} ${widget.unit}',
                          style: TextStyle(
                            fontSize: 14.5,
                            fontWeight: FontWeight.w800,
                            color: exceedsStock
                                ? AppTheme.dangerFg
                                : AppTheme.primaryDark,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                  ],
                  Row(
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
                              fontFeatures: const [
                                FontFeature.tabularFigures(),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ],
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
