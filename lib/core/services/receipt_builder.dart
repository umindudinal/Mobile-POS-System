import 'dart:typed_data';
import 'package:esc_pos_utils_plus/esc_pos_utils_plus.dart';
import 'package:image/image.dart' as img;
import 'package:intl/intl.dart';
import '../../features/billing/providers/cart_provider.dart';

class ReceiptBuilder {
  static img.Image? _prepareThermalLogo(Uint8List logoBytes, PaperSize size) {
    try {
      final decoded = img.decodeImage(logoBytes);
      if (decoded == null) return null;

      // Flatten transparent pixels onto white so thermal paper stays clean
      final flattened = img.Image(
        width: decoded.width,
        height: decoded.height,
      );
      img.fill(flattened, color: img.ColorRgb8(255, 255, 255));
      img.compositeImage(flattened, decoded);

      final maxWidth = size == PaperSize.mm80 ? 220 : 160;
      final resized = flattened.width > maxWidth
          ? img.copyResize(flattened, width: maxWidth)
          : flattened;

      return img.grayscale(resized);
    } catch (_) {
      return null;
    }
  }

  static Future<List<int>> buildGroceryReceipt({
    required String shopName,
    required String shopAddress,
    required String shopPhone,
    required String billNumber,
    DateTime? createdAt,
    String? customerName,
    String? cashierName,
    required List<CartItem> items,
    required double subtotal,
    required double discount,
    required double totalAmount,
    required double paidAmount,
    required String paymentMethod,
    String footerMessage = 'Thank you! Come again.',
    PaperSize paperSize = PaperSize.mm58,
    Uint8List? logoBytes,
  }) async {
    final profile = await CapabilityProfile.load();
    final generator = Generator(paperSize, profile);
    List<int> bytes = [];

    final dateStr =
        DateFormat('yyyy-MM-dd hh:mm a').format(createdAt ?? DateTime.now());
    final balance = paidAmount - totalAmount;

    // Optional Shop Logo
    if (logoBytes != null && logoBytes.isNotEmpty) {
      final thermalLogo = _prepareThermalLogo(logoBytes, paperSize);
      if (thermalLogo != null) {
        bytes += generator.imageRaster(thermalLogo, align: PosAlign.center);
        bytes += generator.feed(1);
      }
    }

    // Shop Header
    bytes += generator.text(
      shopName,
      styles: const PosStyles(
        align: PosAlign.center,
        bold: true,
        height: PosTextSize.size2,
        width: PosTextSize.size1,
      ),
    );
    bytes += generator.text(
      shopAddress,
      styles: const PosStyles(align: PosAlign.center),
    );
    bytes += generator.text(
      'Tel: $shopPhone',
      styles: const PosStyles(align: PosAlign.center),
    );
    bytes += generator.hr();

    // Bill Info
    bytes += generator.text('Bill: $billNumber');
    bytes += generator.text('Date: $dateStr');
    bytes += generator.text('Pay : ${paymentMethod.toUpperCase()}');
    if (cashierName != null && cashierName.trim().isNotEmpty) {
      bytes += generator.text('Staff: ${cashierName.trim()}');
    }
    if (customerName != null && customerName.trim().isNotEmpty) {
      bytes += generator.text('Cust: ${customerName.trim()}');
    }
    bytes += generator.hr();

    // Column Header
    bytes += generator.row([
      PosColumn(text: 'Item', width: 6, styles: const PosStyles(bold: true)),
      PosColumn(text: 'Qty', width: 2, styles: const PosStyles(bold: true, align: PosAlign.right)),
      PosColumn(text: 'Total', width: 4, styles: const PosStyles(bold: true, align: PosAlign.right)),
    ]);
    bytes += generator.hr(ch: '-');

    // Items
    for (final item in items) {
      bytes += generator.text(item.name);
      bytes += generator.row([
        PosColumn(
          text: '@ ${item.unitPrice.toStringAsFixed(2)}/${item.unit}',
          width: 6,
        ),
        PosColumn(
          text: item.unit == 'pcs'
              ? item.qty.toStringAsFixed(0)
              : item.qty.toStringAsFixed(2),
          width: 2,
          styles: const PosStyles(align: PosAlign.right),
        ),
        PosColumn(
          text: item.totalPrice.toStringAsFixed(2),
          width: 4,
          styles: const PosStyles(align: PosAlign.right),
        ),
      ]);
    }

    bytes += generator.hr();

    // Totals
    bytes += generator.row([
      PosColumn(text: 'Subtotal', width: 6),
      PosColumn(
        text: 'Rs. ${subtotal.toStringAsFixed(2)}',
        width: 6,
        styles: const PosStyles(align: PosAlign.right),
      ),
    ]);

    if (discount > 0) {
      bytes += generator.row([
        PosColumn(text: 'Discount', width: 6),
        PosColumn(
          text: '-Rs. ${discount.toStringAsFixed(2)}',
          width: 6,
          styles: const PosStyles(align: PosAlign.right),
        ),
      ]);
    }

    bytes += generator.row([
      PosColumn(
        text: 'TOTAL',
        width: 5,
        styles: const PosStyles(bold: true, height: PosTextSize.size2),
      ),
      PosColumn(
        text: 'Rs. ${totalAmount.toStringAsFixed(2)}',
        width: 7,
        styles: const PosStyles(
          bold: true,
          align: PosAlign.right,
          height: PosTextSize.size2,
        ),
      ),
    ]);

    bytes += generator.hr(ch: '-');
    bytes += generator.row([
      PosColumn(text: 'Paid', width: 6),
      PosColumn(
        text: 'Rs. ${paidAmount.toStringAsFixed(2)}',
        width: 6,
        styles: const PosStyles(align: PosAlign.right),
      ),
    ]);
    if (balance >= 0) {
      bytes += generator.row([
        PosColumn(text: 'Balance', width: 6),
        PosColumn(
          text: 'Rs. ${balance.toStringAsFixed(2)}',
          width: 6,
          styles: const PosStyles(align: PosAlign.right),
        ),
      ]);
    } else {
      bytes += generator.row([
        PosColumn(text: 'Due (Credit)', width: 6, styles: const PosStyles(bold: true)),
        PosColumn(
          text: 'Rs. ${(-balance).toStringAsFixed(2)}',
          width: 6,
          styles: const PosStyles(bold: true, align: PosAlign.right),
        ),
      ]);
    }

    bytes += generator.feed(1);
    if (footerMessage.trim().isNotEmpty) {
      bytes += generator.text(
        footerMessage.trim(),
        styles: const PosStyles(align: PosAlign.center, bold: true),
      );
    }
    bytes += generator.feed(2);
    bytes += generator.cut();

    return bytes;
  }
}