import 'package:flutter/material.dart';

class WeightInputDialog extends StatefulWidget {
  final String productName;
  final String unit;
  final double unitPrice;

  const WeightInputDialog({
    super.key,
    required this.productName,
    required this.unit,
    required this.unitPrice,
  });

  @override
  State<WeightInputDialog> createState() => _WeightInputDialogState();
}

class _WeightInputDialogState extends State<WeightInputDialog> {
  final _qtyCtrl = TextEditingController(text: '1.0');

  @override
  void dispose() {
    _qtyCtrl.dispose();
    super.dispose();
  }

  void _setPreset(double val) {
    setState(() {
      _qtyCtrl.text = val.toString();
    });
  }

  @override
  Widget build(BuildContext context) {
    final qty = double.tryParse(_qtyCtrl.text) ?? 0.0;
    final total = qty * widget.unitPrice;

    return AlertDialog(
      title: Text(widget.productName),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TextField(
            controller: _qtyCtrl,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: InputDecoration(
              labelText: 'Quantity (${widget.unit})',
              border: const OutlineInputBorder(),
            ),
            onChanged: (_) => setState(() {}),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            children: [
              ActionChip(label: const Text('0.25'), onPressed: () => _setPreset(0.25)),
              ActionChip(label: const Text('0.5'), onPressed: () => _setPreset(0.5)),
              ActionChip(label: const Text('1.0'), onPressed: () => _setPreset(1.0)),
              ActionChip(label: const Text('2.0'), onPressed: () => _setPreset(2.0)),
            ],
          ),
          const SizedBox(height: 16),
          Text(
            'Total: Rs. ${total.toStringAsFixed(2)}',
            style: Theme.of(context).textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.bold,
                  color: Colors.green.shade700,
                ),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: qty > 0 ? () => Navigator.pop(context, qty) : null,
          child: const Text('Add'),
        ),
      ],
    );
  }
}