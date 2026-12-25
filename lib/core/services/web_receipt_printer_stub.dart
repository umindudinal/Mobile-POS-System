import '../../features/billing/providers/cart_provider.dart';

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
  return false;
}
