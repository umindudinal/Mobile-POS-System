import 'dart:js_interop';
import 'package:intl/intl.dart';
import '../../features/billing/providers/cart_provider.dart';

@JS('window.open')
external _JSWindow? _windowOpen(String url, String target, String features);

@JS()
extension type _JSWindow(JSObject _) implements JSObject {
  external _JSDocument get document;
  external void focus();
  external void print();
}

@JS()
extension type _JSDocument(JSObject _) implements JSObject {
  external void open();
  external void write(String html);
  external void close();
}

String _esc(String s) {
  return s
      .replaceAll('&', '&amp;')
      .replaceAll('<', '&lt;')
      .replaceAll('>', '&gt;')
      .replaceAll('"', '&quot;');
}

String _fmtMoney(double v) => 'Rs. ${NumberFormat('#,##0.00', 'en_US').format(v)}';

bool printReceiptInBrowser({
  required String shopName,
  required String shopAddress,
  required String shopPhone,
  required String billNumber,
  required DateTime createdAt,
  required List<CartItem> items,
  required double subtotal,
  required double discount,
  required double totalAmount,
  required double paidAmount,
  required String paymentMethod,
  required String footerMessage,
  required int paperWidthMm,
  String? customerName,
  String? cashierName,
  String? logoBase64,
}) {
  final win = _windowOpen('', '_blank', 'width=420,height=640');
  if (win == null) return false;

  final dateStr = DateFormat('yyyy-MM-dd hh:mm a').format(createdAt);
  final creditDue = (totalAmount - paidAmount).clamp(0.0, double.infinity);
  final hasDue = paymentMethod == 'credit' && creditDue > 0.005;
  final balance = (paidAmount - totalAmount).clamp(0.0, double.infinity);

  final itemsHtml = StringBuffer();
  for (final item in items) {
    final qtyStr = item.unit == 'pcs'
        ? item.qty.toStringAsFixed(0)
        : item.qty.toStringAsFixed(2);
    itemsHtml.writeln('''
      <tr>
        <td colspan="3" class="item-name">${_esc(item.name)}</td>
      </tr>
      <tr>
        <td class="muted">@ ${item.unitPrice.toStringAsFixed(2)}/${_esc(item.unit)}</td>
        <td class="right">$qtyStr</td>
        <td class="right">${item.totalPrice.toStringAsFixed(2)}</td>
      </tr>
    ''');
  }

  final html = '''
<!DOCTYPE html>
<html>
<head>
  <meta charset="utf-8" />
  <title>Bill ${_esc(billNumber)}</title>
  <style>
    @page { margin: 4mm; size: ${paperWidthMm}mm auto; }
    body {
      font-family: 'Courier New', Courier, monospace;
      width: ${paperWidthMm == 80 ? '74mm' : '54mm'};
      margin: 0 auto;
      padding: 8px;
      color: #111;
      font-size: 12px;
      line-height: 1.35;
    }
    .center { text-align: center; }
    .right { text-align: right; }
    .bold { font-weight: 700; }
    .shop-name { font-size: 16px; font-weight: 800; margin-bottom: 2px; }
    .hr { border-top: 1px dashed #333; margin: 7px 0; }
    table { width: 100%; border-collapse: collapse; }
    td, th { padding: 2px 0; vertical-align: top; }
    .item-name { font-weight: 700; padding-top: 4px; }
    .muted { color: #444; font-size: 11px; }
    .total-row td { font-size: 15px; font-weight: 800; padding-top: 4px; }
  </style>
</head>
<body>
  ${logoBase64 != null && logoBase64.isNotEmpty ? '<div class="center" style="margin-bottom:6px"><img src="data:image/png;base64,$logoBase64" style="max-height:64px;max-width:140px;object-fit:contain;" /></div>' : ''}
  <div class="center shop-name">${_esc(shopName)}</div>
  ${shopAddress.trim().isNotEmpty ? '<div class="center">${_esc(shopAddress)}</div>' : ''}
  ${shopPhone.trim().isNotEmpty ? '<div class="center">Tel: ${_esc(shopPhone)}</div>' : ''}
  <div class="hr"></div>
  <div>Bill: ${_esc(billNumber)}</div>
  <div>Date: ${_esc(dateStr)}</div>
  <div>Pay : ${_esc(paymentMethod.toUpperCase())}</div>
  ${cashierName != null && cashierName.isNotEmpty ? '<div>Staff: ${_esc(cashierName)}</div>' : ''}
  ${customerName != null && customerName.isNotEmpty ? '<div>Cust: ${_esc(customerName)}</div>' : ''}
  <div class="hr"></div>
  <table>
    <thead>
      <tr>
        <th style="text-align:left">Item</th>
        <th class="right">Qty</th>
        <th class="right">Total</th>
      </tr>
    </thead>
    <tbody>
      $itemsHtml
    </tbody>
  </table>
  <div class="hr"></div>
  <table>
    <tr><td>Subtotal</td><td class="right">${_fmtMoney(subtotal)}</td></tr>
    ${discount > 0 ? '<tr><td>Discount</td><td class="right">-${_fmtMoney(discount)}</td></tr>' : ''}
    <tr class="total-row"><td>TOTAL</td><td class="right">${_fmtMoney(totalAmount)}</td></tr>
  </table>
  <div class="hr"></div>
  <table>
    <tr><td>Paid</td><td class="right">${_fmtMoney(paidAmount)}</td></tr>
    ${hasDue ? '<tr class="bold"><td>Due (Credit)</td><td class="right">${_fmtMoney(creditDue)}</td></tr>' : '<tr class="bold"><td>Balance</td><td class="right">${_fmtMoney(balance)}</td></tr>'}
  </table>
  <div class="hr"></div>
  ${footerMessage.trim().isNotEmpty ? '<div class="center bold" style="margin-top:8px">${_esc(footerMessage)}</div>' : ''}
</body>
</html>
''';

  win.document.open();
  win.document.write(html);
  win.document.close();
  win.focus();
  win.print();
  return true;
}
