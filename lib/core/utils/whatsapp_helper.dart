import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:url_launcher/url_launcher.dart';
import 'currency_formatter.dart';

class WhatsAppHelper {
  /// Normalizes Sri Lankan (and international) phone numbers into the digits-only
  /// E.164 format required by `https://wa.me/<number>` (without leading `+`).
  ///
  /// Examples:
  /// - `077 123 4567` -> `94771234567`
  /// - `771234567` -> `94771234567`
  /// - `+94 71-234-5678` -> `94712345678`
  /// - `0094771234567` -> `94771234567`
  static String? normalizePhone(String? rawPhone) {
    if (rawPhone == null) return null;
    final digits = rawPhone.replaceAll(RegExp(r'[^0-9]'), '');
    if (digits.isEmpty) return null;

    if (digits.startsWith('0094') && digits.length >= 13) {
      return digits.substring(2);
    }
    if (digits.startsWith('94') && digits.length == 11) {
      return digits;
    }
    if (digits.startsWith('0') && digits.length == 10) {
      return '94${digits.substring(1)}';
    }
    if (digits.length == 9 && digits.startsWith('7')) {
      return '94$digits';
    }
    if (digits.length >= 10) {
      return digits;
    }
    return null;
  }

  static String buildCreditReminderMessage({
    required String shopName,
    String? shopPhone,
    required String customerName,
    required double balanceDue,
    required bool isSinhala,
  }) {
    final safeShop = shopName.trim().isEmpty ? 'Grocery POS' : shopName.trim();
    final amountText = CurrencyFormatter.format(balanceDue);
    final phoneLineEn = (shopPhone != null && shopPhone.trim().isNotEmpty)
        ? '\nContact: ${shopPhone.trim()}'
        : '';
    final phoneLineSi = (shopPhone != null && shopPhone.trim().isNotEmpty)
        ? '\nදුරකථන: ${shopPhone.trim()}'
        : '';

    if (isSinhala) {
      return 'ආයුබෝවන් $customerName,\n\n'
          '$safeShop හි ඔබගේ දැනට පවතින හිඟ ණය ශේෂය: *$amountText*\n\n'
          'කරුණාකර ඔබට පහසු වෙලාවක එය පියවීමට කටයුතු කරන්න. ස්තූතියි! 🙏\n'
          '— $safeShop$phoneLineSi';
    }

    return 'Hello $customerName,\n\n'
        'This is a friendly reminder from *$safeShop* regarding your outstanding credit balance of *$amountText*.\n\n'
        'Please settle it at your convenience. Thank you! 🙏\n'
        '— $safeShop$phoneLineEn';
  }

  static Uri buildWhatsAppUri({
    String? phone,
    required String message,
  }) {
    final normalized = normalizePhone(phone);
    final encoded = Uri.encodeComponent(message);
    if (normalized != null) {
      return Uri.parse('https://wa.me/$normalized?text=$encoded');
    }
    return Uri.parse('https://wa.me/?text=$encoded');
  }

  /// Attempts to open WhatsApp with the pre-filled message.
  /// Returns `true` if launched, or `false` (and copies the message to clipboard).
  static Future<bool> launchWhatsAppMessage({
    String? phone,
    required String message,
  }) async {
    final uri = buildWhatsAppUri(phone: phone, message: message);
    try {
      final launched = await launchUrl(
        uri,
        mode: LaunchMode.externalApplication,
      );
      if (launched) return true;
    } catch (_) {}

    await Clipboard.setData(ClipboardData(text: message));
    return false;
  }

  /// Backward-compatible alias used by Credit Reminder & Report Summary actions.
  static Future<bool> launchCreditReminder({
    String? phone,
    required String message,
  }) {
    return launchWhatsAppMessage(phone: phone, message: message);
  }

  /// Formats a clean WhatsApp Digital Receipt for shops without a thermal printer.
  static String buildDigitalReceiptMessage({
    required String shopName,
    String? shopAddress,
    String? shopPhone,
    required String billNumber,
    required DateTime createdAt,
    required String paymentMethod,
    required List<
        ({
          String name,
          String qtyText,
          double unitPrice,
          String unit,
          double totalPrice,
        })> items,
    required double subtotal,
    required double discount,
    required double totalAmount,
    required double paidAmount,
    String? customerName,
    String? cashierName,
    String status = 'completed',
    String? footerMessage,
    bool isSinhala = false,
  }) {
    final safeShop = shopName.trim().isEmpty ? 'Grocery POS' : shopName.trim();
    final dateStr = DateFormat('yyyy-MM-dd hh:mm a').format(createdAt);
    final isVoided = status == 'voided';
    final isCredit = paymentMethod == 'credit';
    final creditDue = (totalAmount - paidAmount).clamp(0.0, double.infinity);
    final hasDue = isCredit && creditDue > 0.005;
    final balance = (paidAmount - totalAmount).clamp(0.0, double.infinity);

    final paymentLabel = switch (paymentMethod) {
      'card' => isSinhala ? 'කාඩ් (Card)' : 'Card',
      'qr' => 'LankaQR',
      'credit' => paidAmount > 0
          ? (isSinhala ? 'අර්ධ ණය (Partial Credit)' : 'Partial Credit')
          : (isSinhala ? 'ණයට (Credit)' : 'Credit'),
      _ => isSinhala ? 'මුදල් (Cash)' : 'Cash',
    };

    final buf = StringBuffer();
    if (isVoided) {
      buf.writeln(
        isSinhala ? '❌ *අවලංගු කළ බිල (VOIDED / REFUNDED)*' : '❌ *VOIDED / REFUNDED*',
      );
    }
    buf.writeln('🧾 *$safeShop*');
    if (shopAddress != null && shopAddress.trim().isNotEmpty) {
      buf.writeln('📍 ${shopAddress.trim()}');
    }
    if (shopPhone != null && shopPhone.trim().isNotEmpty) {
      buf.writeln('📞 ${shopPhone.trim()}');
    }
    buf.writeln('──────────────────');
    buf.writeln('${isSinhala ? 'බිල් අංකය' : 'Bill'}: $billNumber');
    buf.writeln('${isSinhala ? 'දිනය' : 'Date'}: $dateStr');
    buf.writeln('${isSinhala ? 'ගෙවීම' : 'Pay'}: $paymentLabel');
    if (cashierName != null && cashierName.trim().isNotEmpty) {
      buf.writeln('${isSinhala ? 'සේවකයා' : 'Staff'}: ${cashierName.trim()}');
    }
    if (customerName != null && customerName.trim().isNotEmpty) {
      buf.writeln('${isSinhala ? 'පාරිභෝගිකයා' : 'Customer'}: ${customerName.trim()}');
    }

    if (items.isNotEmpty) {
      buf.writeln('──────────────────');
      for (var i = 0; i < items.length; i++) {
        final item = items[i];
        buf.writeln('${i + 1}. ${item.name}');
        buf.writeln(
          '   ${item.qtyText} × ${CurrencyFormatter.format(item.unitPrice)} = *${CurrencyFormatter.format(item.totalPrice)}*',
        );
      }
    }

    buf.writeln('──────────────────');
    buf.writeln(
      '${isSinhala ? 'එකතුව (Subtotal)' : 'Subtotal'}: ${CurrencyFormatter.format(subtotal)}',
    );
    if (discount > 0) {
      buf.writeln(
        '${isSinhala ? 'වට්ටම (Discount)' : 'Discount'}: -${CurrencyFormatter.format(discount)}',
      );
    }
    buf.writeln(
      '*${isSinhala ? 'මුළු මුදල (TOTAL)' : 'TOTAL'}: ${CurrencyFormatter.format(totalAmount)}*',
    );
    buf.writeln(
      '${isSinhala ? 'ගෙවූ මුදල (Paid)' : 'Paid'}: ${CurrencyFormatter.format(paidAmount)}',
    );
    if (hasDue) {
      buf.writeln(
        '*${isSinhala ? 'හිඟ ණය (Credit Due)' : 'Credit Due'}: ${CurrencyFormatter.format(creditDue)}*',
      );
    } else {
      buf.writeln(
        '${isSinhala ? 'ඉතුරු (Balance)' : 'Balance'}: ${CurrencyFormatter.format(balance)}',
      );
    }

    if (footerMessage != null && footerMessage.trim().isNotEmpty) {
      buf.writeln('──────────────────');
      buf.writeln('${footerMessage.trim()} 🙏');
    }
    return buf.toString().trim();
  }

  static String buildReportSummaryMessage({
    required String shopName,
    required String periodLabel,
    required double totalSales,
    required int billCount,
    required double cashSales,
    double cardSales = 0.0,
    double qrSales = 0.0,
    required double creditCollections,
    required double creditSales,
    required double totalProfit,
    required double totalDiscounts,
    required double totalCreditDue,
    required int lowStockCount,
    required List<({String name, String qtyText, double revenue})> topItems,
    required bool isSinhala,
  }) {
    final safeShop = shopName.trim().isEmpty ? 'Grocery POS' : shopName.trim();
    final cashInDrawer = cashSales + creditCollections;
    final buf = StringBuffer();

    if (isSinhala) {
      buf.writeln('📊 *$safeShop — විකුණුම් වාර්තාව*');
      buf.writeln('📅 $periodLabel');
      buf.writeln('──────────────────');
      buf.writeln('• මුළු විකුණුම්: *${CurrencyFormatter.format(totalSales)}* ($billCount බිල්)');
      if (totalDiscounts > 0) {
        buf.writeln('• වට්ටම් (Discounts): -${CurrencyFormatter.format(totalDiscounts)}');
      }
      buf.writeln('• ඇස්තමේන්තු ලාභය: ${CurrencyFormatter.format(totalProfit)}');
      buf.writeln('');
      buf.writeln('💵 *Cash Drawer සාරාංශය*');
      buf.writeln('• මුදල් විකුණුම් (Cash): ${CurrencyFormatter.format(cashSales)}');
      buf.writeln('• ලැබුණු ණය ගෙවීම්: +${CurrencyFormatter.format(creditCollections)}');
      buf.writeln('• *අතේ තියෙන්න ඕන මුදල: ${CurrencyFormatter.format(cashInDrawer)}*');
      if (cardSales > 0 || qrSales > 0) {
        buf.writeln('');
        buf.writeln('💳 *Digital ගෙවීම්*');
        if (cardSales > 0) {
          buf.writeln('• Card: ${CurrencyFormatter.format(cardSales)}');
        }
        if (qrSales > 0) {
          buf.writeln('• LankaQR: ${CurrencyFormatter.format(qrSales)}');
        }
      }
      buf.writeln('');
      buf.writeln('📒 *ණය තොරතුරු*');
      buf.writeln('• අලුත් ණය බිල්: ${CurrencyFormatter.format(creditSales)}');
      buf.writeln('• මුළු හිඟ ණය: ${CurrencyFormatter.format(totalCreditDue)}');
      if (topItems.isNotEmpty) {
        buf.writeln('');
        buf.writeln('🏆 *වැඩියෙන්ම විකිණුණු භාණ්ඩ*');
        for (var i = 0; i < topItems.length; i++) {
          final item = topItems[i];
          buf.writeln(
            '${i + 1}. ${item.name} (${item.qtyText}) — ${CurrencyFormatter.format(item.revenue)}',
          );
        }
      }
      if (lowStockCount > 0) {
        buf.writeln('');
        buf.writeln('⚠️ අඩු තොග භාණ්ඩ: $lowStockCount');
      }
      return buf.toString().trim();
    }

    buf.writeln('📊 *$safeShop — Sales Report*');
    buf.writeln('📅 $periodLabel');
    buf.writeln('──────────────────');
    buf.writeln('• Total Sales: *${CurrencyFormatter.format(totalSales)}* ($billCount bills)');
    if (totalDiscounts > 0) {
      buf.writeln('• Discounts: -${CurrencyFormatter.format(totalDiscounts)}');
    }
    buf.writeln('• Est. Profit: ${CurrencyFormatter.format(totalProfit)}');
    buf.writeln('');
    buf.writeln('💵 *Cash Drawer Summary*');
    buf.writeln('• Cash Sales: ${CurrencyFormatter.format(cashSales)}');
    buf.writeln('• Credit Collected: +${CurrencyFormatter.format(creditCollections)}');
    buf.writeln('• *Expected Cash in Drawer: ${CurrencyFormatter.format(cashInDrawer)}*');
    if (cardSales > 0 || qrSales > 0) {
      buf.writeln('');
      buf.writeln('💳 *Digital Payments*');
      if (cardSales > 0) {
        buf.writeln('• Card: ${CurrencyFormatter.format(cardSales)}');
      }
      if (qrSales > 0) {
        buf.writeln('• LankaQR: ${CurrencyFormatter.format(qrSales)}');
      }
    }
    buf.writeln('');
    buf.writeln('📒 *Credit Summary*');
    buf.writeln('• New Credit Sales: ${CurrencyFormatter.format(creditSales)}');
    buf.writeln('• Total Credit Due: ${CurrencyFormatter.format(totalCreditDue)}');
    if (topItems.isNotEmpty) {
      buf.writeln('');
      buf.writeln('🏆 *Top Selling Items*');
      for (var i = 0; i < topItems.length; i++) {
        final item = topItems[i];
        buf.writeln(
          '${i + 1}. ${item.name} (${item.qtyText}) — ${CurrencyFormatter.format(item.revenue)}',
        );
      }
    }
    if (lowStockCount > 0) {
      buf.writeln('');
      buf.writeln('⚠️ Low Stock Alerts: $lowStockCount items');
    }
    return buf.toString().trim();
  }

  static Future<bool> launchPhoneCall(String phone) async {
    final cleaned = phone.replaceAll(RegExp(r'[^0-9+]'), '');
    if (cleaned.isEmpty) return false;
    try {
      return await launchUrl(Uri.parse('tel:$cleaned'));
    } catch (_) {
      return false;
    }
  }
}
