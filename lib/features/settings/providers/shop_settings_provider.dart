import 'package:esc_pos_utils_plus/esc_pos_utils_plus.dart';
import 'package:flutter_riverpod/legacy.dart';
import 'package:shared_preferences/shared_preferences.dart';

class ShopSettings {
  final String shopName;
  final String shopAddress;
  final String shopPhone;
  final String receiptFooter;
  final int paperWidthMm; // 58 or 80
  final bool autoPrintReceipt;

  const ShopSettings({
    this.shopName = 'My Grocery Shop',
    this.shopAddress = 'Main Street, City',
    this.shopPhone = '077 123 4567',
    this.receiptFooter = 'Thank you! Come again.',
    this.paperWidthMm = 58,
    this.autoPrintReceipt = true,
  });

  PaperSize get paperSize =>
      paperWidthMm == 80 ? PaperSize.mm80 : PaperSize.mm58;

  ShopSettings copyWith({
    String? shopName,
    String? shopAddress,
    String? shopPhone,
    String? receiptFooter,
    int? paperWidthMm,
    bool? autoPrintReceipt,
  }) {
    return ShopSettings(
      shopName: shopName ?? this.shopName,
      shopAddress: shopAddress ?? this.shopAddress,
      shopPhone: shopPhone ?? this.shopPhone,
      receiptFooter: receiptFooter ?? this.receiptFooter,
      paperWidthMm: paperWidthMm ?? this.paperWidthMm,
      autoPrintReceipt: autoPrintReceipt ?? this.autoPrintReceipt,
    );
  }
}

class ShopSettingsNotifier extends StateNotifier<ShopSettings> {
  static const _kShopName = 'shop_name';
  static const _kShopAddress = 'shop_address';
  static const _kShopPhone = 'shop_phone';
  static const _kReceiptFooter = 'receipt_footer';
  static const _kPaperWidthMm = 'paper_width_mm';
  static const _kAutoPrint = 'auto_print_receipt';

  ShopSettingsNotifier() : super(const ShopSettings()) {
    load();
  }

  Future<void> load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      state = ShopSettings(
        shopName: prefs.getString(_kShopName) ?? state.shopName,
        shopAddress: prefs.getString(_kShopAddress) ?? state.shopAddress,
        shopPhone: prefs.getString(_kShopPhone) ?? state.shopPhone,
        receiptFooter: prefs.getString(_kReceiptFooter) ?? state.receiptFooter,
        paperWidthMm: prefs.getInt(_kPaperWidthMm) ?? state.paperWidthMm,
        autoPrintReceipt: prefs.getBool(_kAutoPrint) ?? state.autoPrintReceipt,
      );
    } catch (_) {
      // Keep defaults if SharedPreferences is unavailable (e.g., widget tests)
    }
  }

  Future<void> save(ShopSettings updated) async {
    state = updated;
    final prefs = await SharedPreferences.getInstance();
    await Future.wait([
      prefs.setString(_kShopName, updated.shopName),
      prefs.setString(_kShopAddress, updated.shopAddress),
      prefs.setString(_kShopPhone, updated.shopPhone),
      prefs.setString(_kReceiptFooter, updated.receiptFooter),
      prefs.setInt(_kPaperWidthMm, updated.paperWidthMm),
      prefs.setBool(_kAutoPrint, updated.autoPrintReceipt),
    ]);
  }
}

final shopSettingsProvider =
    StateNotifierProvider<ShopSettingsNotifier, ShopSettings>((ref) {
  return ShopSettingsNotifier();
});
