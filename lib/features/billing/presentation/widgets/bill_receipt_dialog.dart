import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import '../../../../core/services/printer_service.dart';
import '../../../../core/services/receipt_builder.dart';
import '../../../../core/services/web_receipt_printer.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/currency_formatter.dart';
import '../../../../core/utils/whatsapp_helper.dart';
import '../../../settings/providers/shop_settings_provider.dart';
import '../../providers/cart_provider.dart';

class BillReceiptDialog extends StatefulWidget {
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
  final bool isHistoryView;
  final bool isSinhala;
  final String status;
  final Future<bool> Function()? onVoidBill;

  const BillReceiptDialog({
    super.key,
    required this.shopSettings,
    required this.billNumber,
    required this.createdAt,
    required this.items,
    required this.subtotal,
    required this.discount,
    required this.totalAmount,
    required this.paidAmount,
    required this.paymentMethod,
    this.customerName,
    this.customerPhone,
    this.cashierName,
    this.printed = false,
    this.isHistoryView = false,
    this.isSinhala = false,
    this.status = 'completed',
    this.onVoidBill,
  });

  @override
  State<BillReceiptDialog> createState() => _BillReceiptDialogState();
}

class _BillReceiptDialogState extends State<BillReceiptDialog> {
  bool _printing = false;

  String _formatQty(double qty, String unit) {
    if (unit == 'pcs' || qty == qty.roundToDouble()) {
      return qty.toStringAsFixed(0);
    }
    return qty.toStringAsFixed(2);
  }

  String _buildWhatsAppReceiptText() {
    final shop = widget.shopSettings;
    return WhatsAppHelper.buildDigitalReceiptMessage(
      shopName: shop.shopName,
      shopAddress: shop.shopAddress,
      shopPhone: shop.shopPhone,
      billNumber: widget.billNumber,
      createdAt: widget.createdAt,
      paymentMethod: widget.paymentMethod,
      items: widget.items
          .map(
            (i) => (
              name: i.name,
              qtyText: '${_formatQty(i.qty, i.unit)} ${i.unit}',
              unitPrice: i.unitPrice,
              unit: i.unit,
              totalPrice: i.totalPrice,
            ),
          )
          .toList(),
      subtotal: widget.subtotal,
      discount: widget.discount,
      totalAmount: widget.totalAmount,
      paidAmount: widget.paidAmount,
      customerName: widget.customerName,
      cashierName: widget.cashierName,
      status: widget.status,
      footerMessage: shop.receiptFooter,
      isSinhala: widget.isSinhala,
    );
  }

  Future<void> _copyDigitalReceipt() async {
    final text = _buildWhatsAppReceiptText();
    await Clipboard.setData(ClipboardData(text: text));
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: AppTheme.primaryGreen,
          content: Text(
            widget.isSinhala
                ? 'බිල clipboard එකට copy කළා!'
                : 'Digital receipt copied to clipboard!',
          ),
        ),
      );
    }
  }

  Future<void> _shareViaWhatsApp() async {
    final message = _buildWhatsAppReceiptText();
    String? targetPhone = widget.customerPhone;

    // If no customer phone is saved (walk-in sale), let cashier optionally type
    // a phone number or send directly via WhatsApp contact picker.
    if (targetPhone == null || targetPhone.trim().isEmpty) {
      final result = await showDialog<({bool send, String? phone})>(
        context: context,
        builder: (_) => _WhatsAppReceiptPhoneDialog(
          isSinhala: widget.isSinhala,
          onCopyOnly: _copyDigitalReceipt,
        ),
      );
      if (result == null || !result.send) return;
      targetPhone = result.phone;
    }

    final launched = await WhatsAppHelper.launchWhatsAppMessage(
      phone: targetPhone,
      message: message,
    );

    if (!launched && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: AppTheme.primaryGreen,
          content: Text(
            widget.isSinhala
                ? 'WhatsApp open කරන්න බැරි වුණා — බිල clipboard එකට copy කළා!'
                : 'Could not open WhatsApp — digital receipt copied to clipboard!',
          ),
        ),
      );
    }
  }

  Future<bool> _executePrint() async {
    final shop = widget.shopSettings;
    if (PrinterService.isSupported) {
      final bytes = await ReceiptBuilder.buildGroceryReceipt(
        shopName: shop.shopName,
        shopAddress: shop.shopAddress,
        shopPhone: shop.shopPhone,
        billNumber: widget.billNumber,
        createdAt: widget.createdAt,
        customerName: widget.customerName,
        cashierName: widget.cashierName,
        items: widget.items,
        subtotal: widget.subtotal,
        discount: widget.discount,
        totalAmount: widget.totalAmount,
        paidAmount: widget.paidAmount,
        paymentMethod: widget.paymentMethod,
        footerMessage: shop.receiptFooter,
        paperSize: shop.paperSize,
        logoBytes: shop.logoBytes,
      );
      return PrinterService.printBytes(bytes);
    }

    return printReceiptInBrowser(
      shopName: shop.shopName,
      shopAddress: shop.shopAddress,
      shopPhone: shop.shopPhone,
      billNumber: widget.billNumber,
      createdAt: widget.createdAt,
      items: widget.items,
      subtotal: widget.subtotal,
      discount: widget.discount,
      totalAmount: widget.totalAmount,
      paidAmount: widget.paidAmount,
      paymentMethod: widget.paymentMethod,
      footerMessage: shop.receiptFooter,
      paperWidthMm: shop.paperWidthMm,
      customerName: widget.customerName,
      cashierName: widget.cashierName,
      logoBase64: shop.logoBase64,
    );
  }

  Future<void> _handlePrint() async {
    if (_printing) return;
    setState(() => _printing = true);
    try {
      final ok = await _executePrint();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: ok ? AppTheme.primaryGreen : AppTheme.dangerFg,
            content: Text(
              ok
                  ? (PrinterService.isSupported
                      ? 'Bill sent to printer!'
                      : 'Print window opened!')
                  : (PrinterService.isSupported
                      ? 'Printer connect කරලා නෑ. Settings → Bluetooth Printer බලන්න.'
                      : 'Browser pop-up blocked. Please allow pop-ups to print.'),
            ),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _printing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isCredit = widget.paymentMethod == 'credit';
    final isCard = widget.paymentMethod == 'card';
    final isQr = widget.paymentMethod == 'qr';
    final isVoided = widget.status == 'voided';
    final creditDue =
        (widget.totalAmount - widget.paidAmount).clamp(0.0, double.infinity);
    final hasDue = isCredit && creditDue > 0.005;
    final balance =
        (widget.paidAmount - widget.totalAmount).clamp(0.0, double.infinity);
    final paymentLabel = switch (widget.paymentMethod) {
      'card' => 'Card Payment',
      'qr' => 'LankaQR Payment',
      'credit' => widget.paidAmount > 0
          ? 'Partial Credit (අර්ධ ණය)'
          : 'Credit Sale (ණයට)',
      _ => 'Cash Sale',
    };
    final paymentColor = isVoided || isCredit
        ? AppTheme.dangerFg
        : isCard
            ? AppTheme.infoFg
            : isQr
                ? const Color(0xFF7C3AED)
                : AppTheme.primaryGreen;
    final dateStr = DateFormat('yyyy-MM-dd hh:mm a').format(widget.createdAt);
    final shop = widget.shopSettings;
    final logoBytes = shop.logoBytes;

    return AlertDialog(
      insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
      titlePadding: const EdgeInsets.fromLTRB(20, 18, 20, 8),
      contentPadding: const EdgeInsets.fromLTRB(16, 4, 16, 14),
      actionsPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
      title: Row(
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: isVoided ? AppTheme.dangerBg : AppTheme.primaryLight,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(
              isVoided ? Icons.block_rounded : Icons.receipt_long_rounded,
              color: isVoided ? AppTheme.dangerFg : AppTheme.primaryGreen,
              size: 22,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  isVoided
                      ? 'Voided / Refunded Bill'
                      : widget.isHistoryView
                          ? 'Past Bill Receipt'
                          : widget.printed
                              ? 'Bill Saved & Printed'
                              : 'Bill Receipt',
                  style: const TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w800,
                    color: AppTheme.textPrimary,
                  ),
                ),
                Text(
                  isVoided ? 'VOIDED • $paymentLabel' : paymentLabel,
                  style: TextStyle(
                    fontSize: 12,
                    color: paymentColor,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
      content: SizedBox(
        width: 320,
        child: SingleChildScrollView(
          child: Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: const Color(0xFFFCFBF7),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: AppTheme.borderSubtle),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.04),
                  blurRadius: 8,
                  offset: const Offset(0, 2),
                ),
              ],
            ),
            child: DefaultTextStyle(
              style: const TextStyle(
                fontFamily: 'monospace',
                fontSize: 12,
                color: Color(0xFF1F2937),
                height: 1.4,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (isVoided) ...[
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 6,
                      ),
                      margin: const EdgeInsets.only(bottom: 10),
                      decoration: BoxDecoration(
                        color: AppTheme.dangerBg,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(
                          color: AppTheme.dangerFg.withValues(alpha: 0.4),
                        ),
                      ),
                      child: const Text(
                        'VOIDED / REFUNDED',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w900,
                          letterSpacing: 1.2,
                          color: AppTheme.dangerFg,
                        ),
                      ),
                    ),
                  ],
                  // Shop Header
                  if (logoBytes != null) ...[
                    Center(
                      child: Image.memory(
                        logoBytes,
                        height: 60,
                        fit: BoxFit.contain,
                      ),
                    ),
                    const SizedBox(height: 6),
                  ],
                  Text(
                    shop.shopName,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  if (shop.shopAddress.trim().isNotEmpty)
                    Text(
                      shop.shopAddress.trim(),
                      textAlign: TextAlign.center,
                      style: const TextStyle(fontSize: 11.5),
                    ),
                  if (shop.shopPhone.trim().isNotEmpty)
                    Text(
                      'Tel: ${shop.shopPhone.trim()}',
                      textAlign: TextAlign.center,
                      style: const TextStyle(fontSize: 11.5),
                    ),
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 8),
                    child: Divider(height: 1, color: Color(0xFF9CA3AF)),
                  ),

                  // Bill Meta
                  Text('Bill: ${widget.billNumber}'),
                  Text('Date: $dateStr'),
                  Text('Pay : ${widget.paymentMethod.toUpperCase()}'),
                  if (widget.cashierName != null &&
                      widget.cashierName!.isNotEmpty)
                    Text('Staff: ${widget.cashierName}'),
                  if (widget.customerName != null &&
                      widget.customerName!.isNotEmpty)
                    Text('Cust: ${widget.customerName}'),
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 8),
                    child: Divider(height: 1, color: Color(0xFF9CA3AF)),
                  ),

                  // Column Header
                  const Row(
                    children: [
                      Expanded(
                        flex: 5,
                        child: Text(
                          'Item',
                          style: TextStyle(fontWeight: FontWeight.w800),
                        ),
                      ),
                      SizedBox(
                        width: 44,
                        child: Text(
                          'Qty',
                          textAlign: TextAlign.right,
                          style: TextStyle(fontWeight: FontWeight.w800),
                        ),
                      ),
                      SizedBox(
                        width: 78,
                        child: Text(
                          'Total',
                          textAlign: TextAlign.right,
                          style: TextStyle(fontWeight: FontWeight.w800),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),

                  // Line Items
                  ...widget.items.map((item) {
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 6),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            item.name,
                            style: const TextStyle(fontWeight: FontWeight.w700),
                          ),
                          Row(
                            children: [
                              Expanded(
                                flex: 5,
                                child: Text(
                                  '@ ${item.unitPrice.toStringAsFixed(2)}/${item.unit}',
                                  style: const TextStyle(
                                    fontSize: 11,
                                    color: Color(0xFF4B5563),
                                  ),
                                ),
                              ),
                              SizedBox(
                                width: 44,
                                child: Text(
                                  _formatQty(item.qty, item.unit),
                                  textAlign: TextAlign.right,
                                ),
                              ),
                              SizedBox(
                                width: 78,
                                child: Text(
                                  item.totalPrice.toStringAsFixed(2),
                                  textAlign: TextAlign.right,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    );
                  }),

                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 8),
                    child: Divider(height: 1, color: Color(0xFF9CA3AF)),
                  ),

                  // Totals
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text('Subtotal'),
                      Text(CurrencyFormatter.format(widget.subtotal)),
                    ],
                  ),
                  if (widget.discount > 0)
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text(
                          'Discount',
                          style: TextStyle(color: AppTheme.dangerFg),
                        ),
                        Text(
                          '-${CurrencyFormatter.format(widget.discount)}',
                          style: const TextStyle(color: AppTheme.dangerFg),
                        ),
                      ],
                    ),
                  const SizedBox(height: 4),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text(
                        'TOTAL',
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      Text(
                        CurrencyFormatter.format(widget.totalAmount),
                        style: const TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w800,
                          color: AppTheme.primaryDark,
                        ),
                      ),
                    ],
                  ),
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 8),
                    child: Divider(height: 1, color: Color(0xFF9CA3AF)),
                  ),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text('Paid'),
                      Text(CurrencyFormatter.format(widget.paidAmount)),
                    ],
                  ),
                  const SizedBox(height: 2),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        hasDue ? 'Due (Credit)' : 'Balance',
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w800,
                          color: hasDue
                              ? AppTheme.dangerFg
                              : AppTheme.primaryDark,
                        ),
                      ),
                      Text(
                        CurrencyFormatter.format(
                          hasDue ? creditDue : balance,
                        ),
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w800,
                          color: hasDue
                              ? AppTheme.dangerFg
                              : AppTheme.primaryDark,
                        ),
                      ),
                    ],
                  ),
                  if (shop.receiptFooter.trim().isNotEmpty) ...[
                    const SizedBox(height: 12),
                    Text(
                      shop.receiptFooter.trim(),
                      textAlign: TextAlign.center,
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
      actions: [
        Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: FilledButton.tonalIcon(
                    onPressed: _shareViaWhatsApp,
                    style: FilledButton.styleFrom(
                      backgroundColor: const Color(0xFFDCFCE7),
                      foregroundColor: const Color(0xFF15803D),
                    ),
                    icon: const Icon(Icons.chat_rounded, size: 18),
                    label: Text(
                      widget.isSinhala
                          ? 'WhatsApp බිල යවන්න'
                          : 'WhatsApp Receipt',
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                SizedBox(
                  height: 40,
                  width: 44,
                  child: OutlinedButton(
                    onPressed: _copyDigitalReceipt,
                    style: OutlinedButton.styleFrom(
                      padding: EdgeInsets.zero,
                    ),
                    child: const Icon(Icons.copy_rounded, size: 18),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: _printing ? null : _handlePrint,
                    icon: _printing
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.print_rounded, size: 18),
                    label: Text(
                      _printing
                          ? 'Printing...'
                          : widget.isHistoryView
                              ? 'Reprint'
                              : 'Print Bill',
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: FilledButton(
                    onPressed: () => Navigator.pop(context),
                    child: Text(widget.isHistoryView ? 'Close' : 'Done'),
                  ),
                ),
              ],
            ),
            if (widget.isHistoryView &&
                !isVoided &&
                widget.onVoidBill != null) ...[
              const SizedBox(height: 8),
              OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  foregroundColor: AppTheme.dangerFg,
                  side: const BorderSide(color: AppTheme.dangerFg),
                ),
                onPressed: () async {
                  final voided = await widget.onVoidBill!();
                  if (voided && context.mounted) {
                    Navigator.pop(context);
                  }
                },
                icon: const Icon(Icons.undo_rounded, size: 18),
                label: const Text(
                  'Void / Refund Bill',
                  style: TextStyle(fontWeight: FontWeight.w700),
                ),
              ),
            ],
          ],
        ),
      ],
    );
  }
}

class _WhatsAppReceiptPhoneDialog extends StatefulWidget {
  final bool isSinhala;
  final Future<void> Function() onCopyOnly;

  const _WhatsAppReceiptPhoneDialog({
    required this.isSinhala,
    required this.onCopyOnly,
  });

  @override
  State<_WhatsAppReceiptPhoneDialog> createState() =>
      _WhatsAppReceiptPhoneDialogState();
}

class _WhatsAppReceiptPhoneDialogState
    extends State<_WhatsAppReceiptPhoneDialog> {
  final _phoneCtrl = TextEditingController();

  @override
  void dispose() {
    _phoneCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isSi = widget.isSinhala;
    return AlertDialog(
      title: Row(
        children: [
          const Icon(Icons.chat_rounded, color: Color(0xFF15803D)),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              isSi ? 'WhatsApp බිල යවන්න' : 'Send WhatsApp Receipt',
              style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
            ),
          ),
        ],
      ),
      content: SingleChildScrollView(
        child: SizedBox(
          width: 310,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                isSi
                    ? 'Customer ගේ WhatsApp අංකය ඇතුළත් කරන්න — නැත්නම් හිස්ව තියලා WhatsApp වලින් කෙලින්ම තෝරන්න.'
                    : 'Enter customer WhatsApp number — or leave blank to pick a contact in WhatsApp.',
                style: const TextStyle(
                  fontSize: 12.5,
                  color: AppTheme.textSecondary,
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _phoneCtrl,
                autofocus: true,
                keyboardType: TextInputType.phone,
                decoration: InputDecoration(
                  labelText: isSi
                      ? 'WhatsApp අංකය (විකල්පයි)'
                      : 'WhatsApp Number (Optional)',
                  hintText: '077 123 4567',
                  prefixIcon: const Icon(Icons.phone_outlined),
                ),
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(isSi ? 'අවලංගු කරන්න' : 'Cancel'),
        ),
        TextButton(
          onPressed: () async {
            Navigator.pop(context);
            await widget.onCopyOnly();
          },
          child: Text(isSi ? 'Copy කරන්න' : 'Copy'),
        ),
        FilledButton.icon(
          style: FilledButton.styleFrom(
            backgroundColor: const Color(0xFF16A34A),
          ),
          onPressed: () {
            final raw = _phoneCtrl.text.trim();
            Navigator.pop(
              context,
              (send: true, phone: raw.isEmpty ? null : raw),
            );
          },
          icon: const Icon(Icons.send_rounded, size: 16),
          label: Text(isSi ? 'WhatsApp යවන්න' : 'Send'),
        ),
      ],
    );
  }
}
