import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/database/app_database.dart';
import '../../../core/l10n/app_language_provider.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/currency_formatter.dart';

typedef CreditPaymentInput = ({double amount, String? note});

class RecordPaymentDialog extends ConsumerStatefulWidget {
  final Customer customer;

  const RecordPaymentDialog({
    super.key,
    required this.customer,
  });

  static Future<CreditPaymentInput?> show(
    BuildContext context, {
    required Customer customer,
  }) {
    return showDialog<CreditPaymentInput>(
      context: context,
      builder: (_) => RecordPaymentDialog(customer: customer),
    );
  }

  @override
  ConsumerState<RecordPaymentDialog> createState() =>
      _RecordPaymentDialogState();
}

class _RecordPaymentDialogState extends ConsumerState<RecordPaymentDialog> {
  final _amountCtrl = TextEditingController();
  final _noteCtrl = TextEditingController();

  @override
  void dispose() {
    _amountCtrl.dispose();
    _noteCtrl.dispose();
    super.dispose();
  }

  void _setAmount(double val) {
    _amountCtrl.text = val == val.roundToDouble()
        ? val.toStringAsFixed(0)
        : val.toStringAsFixed(2);
    _amountCtrl.selection = TextSelection.fromPosition(
      TextPosition(offset: _amountCtrl.text.length),
    );
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final s = ref.watch(appStringsProvider);
    final due = widget.customer.creditBalance;
    final paid = double.tryParse(_amountCtrl.text.trim()) ?? 0.0;
    final exceedsDue = paid > due + 0.01;
    final remaining = (due - paid).clamp(0.0, double.infinity);
    final canSubmit = paid > 0 && !exceedsDue;

    return AlertDialog(
      title: Text(
        '${s.t('Record Payment', 'ණය ගෙවීම')}: ${widget.customer.name}',
        style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
      ),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              decoration: BoxDecoration(
                color: AppTheme.dangerBg,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Wrap(
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 8,
                runSpacing: 4,
                children: [
                  Text(
                    s.t('Balance Due', 'හිඟ ණය ශේෂය'),
                    style: const TextStyle(
                      fontWeight: FontWeight.w600,
                      color: AppTheme.dangerFg,
                    ),
                  ),
                  Text(
                    CurrencyFormatter.format(due),
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                      color: AppTheme.dangerFg,
                      fontFeatures: [FontFeature.tabularFigures()],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            TextField(
              controller: _amountCtrl,
              autofocus: true,
              keyboardType:
                  const TextInputType.numberWithOptions(decimal: true),
              decoration: InputDecoration(
                labelText: s.t('Paid Amount', 'ගෙවන මුදල'),
                prefixText: 'Rs. ',
                errorMaxLines: 2,
                errorText: exceedsDue
                    ? s.t(
                        'Cannot exceed balance due (${CurrencyFormatter.format(due)})',
                        'හිඟ ණයට (${CurrencyFormatter.format(due)}) වඩා වැඩි මුදලක් ඇතුළත් කළ නොහැක',
                      )
                    : null,
              ),
              onChanged: (_) => setState(() {}),
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: [
                ActionChip(
                  label: Text(s.t('Full Amount', 'සම්පූර්ණ මුදල')),
                  onPressed: () => _setAmount(due),
                ),
                if (due >= 200)
                  ActionChip(
                    label: const Text('50%'),
                    onPressed: () => _setAmount((due / 2).roundToDouble()),
                  ),
                if (due > 500)
                  ActionChip(
                    label: const Text('Rs. 500'),
                    onPressed: () => _setAmount(500),
                  ),
                if (due > 1000)
                  ActionChip(
                    label: const Text('Rs. 1,000'),
                    onPressed: () => _setAmount(1000),
                  ),
              ],
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _noteCtrl,
              decoration: InputDecoration(
                labelText: s.t('Note (Optional)', 'සටහන (විකල්පයි)'),
                hintText: s.t('e.g., Cash / Bank transfer', 'උදා: Cash / Bank'),
              ),
            ),
            if (canSubmit) ...[
              const SizedBox(height: 12),
              Container(
                width: double.infinity,
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                decoration: BoxDecoration(
                  color: AppTheme.primaryLight,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: 8,
                  runSpacing: 4,
                  children: [
                    Text(
                      s.t('Remaining Due', 'ඉතිරි ණය'),
                      style: const TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                        color: AppTheme.primaryDark,
                      ),
                    ),
                    Text(
                      CurrencyFormatter.format(remaining),
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w800,
                        color: AppTheme.primaryDark,
                        fontFeatures: [FontFeature.tabularFigures()],
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(s.cancel),
        ),
        FilledButton(
          onPressed: canSubmit
              ? () {
                  final note = _noteCtrl.text.trim();
                  Navigator.pop(context, (
                    amount: paid > due ? due : paid,
                    note: note.isEmpty ? null : note,
                  ));
                }
              : null,
          child: Text(s.t('Confirm Payment', 'ගෙවීම තහවුරු කරන්න')),
        ),
      ],
    );
  }
}
