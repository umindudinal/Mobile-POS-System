import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../../../../core/database/app_database.dart';
import '../../../../core/l10n/app_language_provider.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/currency_formatter.dart';
import '../../../../shared/widgets/empty_state.dart';
import '../../../products/providers/product_list_provider.dart';
import '../../providers/cart_provider.dart';
import '../../providers/held_bills_provider.dart';

/// Prompts for an optional short customer note/label and parks the active cart.
/// Returns the parked [HeldBill], or `null` if canceled.
Future<HeldBill?> showHoldBillDialog(
  BuildContext context,
  WidgetRef ref,
) async {
  final cart = ref.read(cartProvider);
  if (cart.items.isEmpty) return null;

  final note = await showDialog<String>(
    context: context,
    builder: (_) => const _HoldBillDialog(),
  );
  if (note == null) return null;

  final held = ref.read(heldBillsProvider.notifier).holdCart(cart, note: note);
  if (held != null) {
    ref.read(cartProvider.notifier).clearCart();
  }
  return held;
}

class _HoldBillDialog extends ConsumerStatefulWidget {
  const _HoldBillDialog();

  @override
  ConsumerState<_HoldBillDialog> createState() => _HoldBillDialogState();
}

class _HoldBillDialogState extends ConsumerState<_HoldBillDialog> {
  final _noteCtrl = TextEditingController();

  @override
  void dispose() {
    _noteCtrl.dispose();
    super.dispose();
  }

  void _submit() {
    Navigator.pop(context, _noteCtrl.text.trim());
  }

  @override
  Widget build(BuildContext context) {
    final s = ref.watch(appStringsProvider);

    return AlertDialog(
      title: Row(
        children: [
          const Icon(Icons.pause_circle_outline_rounded,
              color: AppTheme.warningFg),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              s.t('Hold / Park Bill', 'බිල තාවකාලිකව තියාගන්න'),
              style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
            ),
          ),
        ],
      ),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              s.t(
                'Park this cart so you can bill the next customer in line, then resume it anytime.',
                'ඊළඟ customer ගේ බිල දාන්න මේ cart එක තාවකාලිකව තියාගෙන පස්සේ resume කරන්න පුළුවන්.',
              ),
              style: const TextStyle(
                fontSize: 13,
                color: AppTheme.textSecondary,
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _noteCtrl,
              autofocus: true,
              textCapitalization: TextCapitalization.words,
              decoration: InputDecoration(
                labelText: s.t('Customer / Note (Optional)', 'සටහන / නම (විකල්පයි)'),
                hintText: s.t('e.g., Customer #1, Red shirt', 'උදා: කමල්, රතු කමිසය'),
                prefixIcon: const Icon(Icons.note_alt_outlined),
              ),
              onSubmitted: (_) => _submit(),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(s.cancel),
        ),
        FilledButton.icon(
          style: FilledButton.styleFrom(backgroundColor: AppTheme.warningFg),
          onPressed: _submit,
          icon: const Icon(Icons.pause_rounded, size: 18),
          label: Text(s.t('Hold Bill', 'තියාගන්න')),
        ),
      ],
    );
  }
}

class HeldBillsBottomSheet extends ConsumerWidget {
  final VoidCallback? onResumed;

  const HeldBillsBottomSheet({super.key, this.onResumed});

  List<CartItem> _refreshStockLimits(
    List<CartItem> heldItems,
    List<Product> latestProducts,
  ) {
    if (latestProducts.isEmpty) return heldItems;
    final byId = {for (final p in latestProducts) p.id: p};
    return heldItems.map((item) {
      final latest = byId[item.productId];
      if (latest == null) return item;
      final clampedQty = latest.stockQty > 0
          ? item.qty.clamp(0.0, latest.stockQty)
          : item.qty;
      return item.copyWith(
        qty: clampedQty,
        maxStock: latest.stockQty > 0 ? latest.stockQty : item.maxStock,
      );
    }).toList();
  }

  Future<void> _resumeBill(
    BuildContext context,
    WidgetRef ref,
    HeldBill bill,
  ) async {
    final s = ref.read(appStringsProvider);
    final activeCart = ref.read(cartProvider);

    if (activeCart.items.isNotEmpty) {
      final action = await showDialog<String>(
        context: context,
        builder: (dialogCtx) => AlertDialog(
          title: Text(
            s.t('Active Cart Not Empty', 'දැනට Cart එකේ භාණ්ඩ ඇත'),
            style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
          ),
          content: Text(
            s.t(
              'You currently have ${activeCart.itemCount} item(s) in the active cart. Do you want to hold the current cart before resuming "${bill.label}"?',
              'දැනට cart එකේ භාණ්ඩ ${activeCart.itemCount}ක් තියෙනවා. "${bill.label}" resume කරන්න කලින් දැනට තියෙන cart එකත් Hold කරන්නද?',
            ),
            style: const TextStyle(
              fontSize: 13.5,
              color: AppTheme.textSecondary,
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogCtx),
              child: Text(s.cancel),
            ),
            OutlinedButton(
              style: OutlinedButton.styleFrom(
                foregroundColor: AppTheme.dangerFg,
                side: const BorderSide(color: AppTheme.dangerFg),
              ),
              onPressed: () => Navigator.pop(dialogCtx, 'replace'),
              child: Text(s.t('Replace', 'ඉවත් කර ගන්න')),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(dialogCtx, 'swap'),
              child: Text(s.t('Hold Current & Resume', 'තියාගෙන Resume කරන්න')),
            ),
          ],
        ),
      );
      if (action == null) return;
      if (action == 'swap') {
        ref.read(heldBillsProvider.notifier).holdCart(activeCart);
      }
    }

    final latestProducts =
        ref.read(productsListProvider).asData?.value ?? const <Product>[];
    final refreshedItems = _refreshStockLimits(bill.items, latestProducts);

    ref.read(cartProvider.notifier).restoreFromHeldBill(
          items: refreshedItems,
          discount: bill.discount,
        );
    ref.read(heldBillsProvider.notifier).removeHeldBill(bill.id);

    if (context.mounted) {
      Navigator.pop(context);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: AppTheme.primaryGreen,
          content: Text(
            s.t(
              'Resumed "${bill.label}" (${bill.itemCount} items)',
              '"${bill.label}" නැවත cart එකට ගත්තා (භාණ්ඩ ${bill.itemCount})',
            ),
          ),
        ),
      );
      onResumed?.call();
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(appStringsProvider);
    final heldBills = ref.watch(heldBillsProvider);
    final timeFmt = DateFormat('hh:mm a');

    return SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * 0.78,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(height: 10),
            Container(
              width: 42,
              height: 4,
              decoration: BoxDecoration(
                color: Colors.grey.shade300,
                borderRadius: BorderRadius.circular(4),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 12, 16, 10),
              child: Row(
                children: [
                  Container(
                    width: 38,
                    height: 38,
                    decoration: BoxDecoration(
                      color: AppTheme.warningBg,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Icon(
                      Icons.pause_circle_filled_rounded,
                      color: AppTheme.warningFg,
                      size: 22,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          s.t('Held Bills', 'තාවකාලිකව තැබූ බිල්'),
                          style: const TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w800,
                            color: AppTheme.textPrimary,
                          ),
                        ),
                        Text(
                          s.t(
                            '${heldBills.length} parked bill(s) waiting',
                            'තාවකාලිකව තැබූ බිල් ${heldBills.length}ක් ඇත',
                          ),
                          style: const TextStyle(
                            fontSize: 12,
                            color: AppTheme.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close_rounded),
                    onPressed: () => Navigator.pop(context),
                  ),
                ],
              ),
            ),
            const Divider(height: 1),
            if (heldBills.isEmpty)
              Padding(
                padding: const EdgeInsets.all(24),
                child: EmptyState(
                  icon: Icons.pause_circle_outline_rounded,
                  title: s.t('No held bills', 'තාවකාලිකව තැබූ බිල් නෑ'),
                  subtitle: s.t(
                    'Use the Hold button in the Cart to park a bill for later.',
                    'Cart එකේ Hold button එකෙන් බිලක් තාවකාලිකව තියාගන්න පුළුවන්.',
                  ),
                ),
              )
            else
              Flexible(
                child: ListView.separated(
                  shrinkWrap: true,
                  padding: const EdgeInsets.fromLTRB(14, 12, 14, 20),
                  itemCount: heldBills.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 10),
                  itemBuilder: (context, index) {
                    final bill = heldBills[index];
                    final previewNames = bill.items
                        .take(2)
                        .map((i) => i.name)
                        .join(', ');
                    final extraCount = bill.items.length - 2;
                    final summaryText = extraCount > 0
                        ? '$previewNames +$extraCount'
                        : previewNames;

                    return Card(
                      child: Padding(
                        padding: const EdgeInsets.all(14),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        bill.label,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                          fontSize: 15,
                                          fontWeight: FontWeight.w800,
                                          color: AppTheme.textPrimary,
                                        ),
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        '${timeFmt.format(bill.heldAt)} • ${bill.itemCount} ${s.t('items', 'භාණ්ඩ')}',
                                        style: const TextStyle(
                                          fontSize: 12,
                                          color: AppTheme.textSecondary,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                Text(
                                  CurrencyFormatter.format(bill.totalAmount),
                                  style: const TextStyle(
                                    fontSize: 16,
                                    fontWeight: FontWeight.w800,
                                    color: AppTheme.primaryDark,
                                    fontFeatures: [FontFeature.tabularFigures()],
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 6),
                            Text(
                              summaryText,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 12.5,
                                color: AppTheme.textSecondary,
                              ),
                            ),
                            const SizedBox(height: 10),
                            Row(
                              children: [
                                Expanded(
                                  child: FilledButton.icon(
                                    onPressed: () =>
                                        _resumeBill(context, ref, bill),
                                    icon: const Icon(
                                      Icons.play_arrow_rounded,
                                      size: 19,
                                    ),
                                    label: Text(
                                      s.t('Resume Bill', 'බිල නැවත ගන්න'),
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                IconButton(
                                  onPressed: () {
                                    ref
                                        .read(heldBillsProvider.notifier)
                                        .removeHeldBill(bill.id);
                                  },
                                  tooltip: s.delete,
                                  style: IconButton.styleFrom(
                                    backgroundColor: AppTheme.dangerBg,
                                    foregroundColor: AppTheme.dangerFg,
                                  ),
                                  icon: const Icon(
                                    Icons.delete_outline_rounded,
                                    size: 20,
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ),
          ],
        ),
      ),
    );
  }
}
