import 'dart:convert';
import 'dart:typed_data';
import 'package:esc_pos_utils_plus/esc_pos_utils_plus.dart';
import 'package:flutter_riverpod/legacy.dart';
import 'package:image/image.dart' as img;
import 'package:shared_preferences/shared_preferences.dart';

class ShopSettings {
  final String shopName;
  final String shopAddress;
  final String shopPhone;
  final String receiptFooter;
  final int paperWidthMm; // 58 or 80
  final bool autoPrintReceipt;
  final String? logoBase64;

  const ShopSettings({
    this.shopName = 'My Grocery Shop',
    this.shopAddress = 'Main Street, City',
    this.shopPhone = '077 123 4567',
    this.receiptFooter = 'Thank you! Come again.',
    this.paperWidthMm = 58,
    this.autoPrintReceipt = true,
    this.logoBase64,
  });

  PaperSize get paperSize =>
      paperWidthMm == 80 ? PaperSize.mm80 : PaperSize.mm58;

  bool get hasLogo => logoBase64 != null && logoBase64!.isNotEmpty;

  Uint8List? get logoBytes {
    if (!hasLogo) return null;
    try {
      return base64Decode(logoBase64!);
    } catch (_) {
      return null;
    }
  }

  ShopSettings copyWith({
    String? shopName,
    String? shopAddress,
    String? shopPhone,
    String? receiptFooter,
    int? paperWidthMm,
    bool? autoPrintReceipt,
    String? logoBase64,
    bool clearLogo = false,
  }) {
    return ShopSettings(
      shopName: shopName ?? this.shopName,
      shopAddress: shopAddress ?? this.shopAddress,
      shopPhone: shopPhone ?? this.shopPhone,
      receiptFooter: receiptFooter ?? this.receiptFooter,
      paperWidthMm: paperWidthMm ?? this.paperWidthMm,
      autoPrintReceipt: autoPrintReceipt ?? this.autoPrintReceipt,
      logoBase64: clearLogo ? null : (logoBase64 ?? this.logoBase64),
    );
  }

  /// Compresses & resizes any uploaded shop logo to a crisp compact PNG
  /// (max 280px wide) suitable for screen receipts, web printing, and 58/80mm thermal printers.
  static String? encodeOptimizedLogo(Uint8List rawBytes) {
    final decoded = img.decodeImage(rawBytes);
    if (decoded == null) return null;

    img.Image resized = decoded;
    if (decoded.width > 280 || decoded.height > 280) {
      if (decoded.width >= decoded.height) {
        resized = img.copyResize(
          decoded,
          width: 280,
          interpolation: img.Interpolation.average,
        );
      } else {
        resized = img.copyResize(
          decoded,
          height: 280,
          interpolation: img.Interpolation.average,
        );
      }
    }

    final pngBytes = img.encodePng(resized);
    return base64Encode(pngBytes);
  }
}

class ShopSettingsNotifier extends StateNotifier<ShopSettings> {
  static const _kShopName = 'shop_name';
  static const _kShopAddress = 'shop_address';
  static const _kShopPhone = 'shop_phone';
  static const _kReceiptFooter = 'receipt_footer';
  static const _kPaperWidthMm = 'paper_width_mm';
  static const _kAutoPrint = 'auto_print_receipt';
  static const _kLogoBase64 = 'shop_logo_base64';

  bool _hasUserModified = false;

  ShopSettingsNotifier() : super(const ShopSettings()) {
    load();
  }

  Future<void> load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      if (_hasUserModified) return;
      state = ShopSettings(
        shopName: prefs.getString(_kShopName) ?? state.shopName,
        shopAddress: prefs.getString(_kShopAddress) ?? state.shopAddress,
        shopPhone: prefs.getString(_kShopPhone) ?? state.shopPhone,
        receiptFooter: prefs.getString(_kReceiptFooter) ?? state.receiptFooter,
        paperWidthMm: prefs.getInt(_kPaperWidthMm) ?? state.paperWidthMm,
        autoPrintReceipt: prefs.getBool(_kAutoPrint) ?? state.autoPrintReceipt,
        logoBase64: prefs.getString(_kLogoBase64),
      );
    } catch (_) {
      // Keep defaults if SharedPreferences is unavailable (e.g., widget tests)
    }
  }

  Future<void> save(ShopSettings updated) async {
    _hasUserModified = true;
    state = updated;
    final prefs = await SharedPreferences.getInstance();
    final futures = <Future<bool>>[
      prefs.setString(_kShopName, updated.shopName),
      prefs.setString(_kShopAddress, updated.shopAddress),
      prefs.setString(_kShopPhone, updated.shopPhone),
      prefs.setString(_kReceiptFooter, updated.receiptFooter),
      prefs.setInt(_kPaperWidthMm, updated.paperWidthMm),
      prefs.setBool(_kAutoPrint, updated.autoPrintReceipt),
    ];
    if (updated.hasLogo) {
      futures.add(prefs.setString(_kLogoBase64, updated.logoBase64!));
    } else {
      futures.add(prefs.remove(_kLogoBase64));
    }
    await Future.wait(futures);
  }

  /// Clears the previous shop's saved profile/logo/printer preferences when
  /// switching to a different shop account on the same device.
  Future<void> resetToDefaults({String? shopName}) async {
    _hasUserModified = true;
    final trimmed = shopName?.trim();
    final defaults = (trimmed != null && trimmed.isNotEmpty)
        ? ShopSettings(shopName: trimmed)
        : const ShopSettings();
    state = defaults;
    try {
      final prefs = await SharedPreferences.getInstance();
      final futures = <Future<bool>>[
        prefs.remove(_kShopAddress),
        prefs.remove(_kShopPhone),
        prefs.remove(_kReceiptFooter),
        prefs.remove(_kPaperWidthMm),
        prefs.remove(_kAutoPrint),
        prefs.remove(_kLogoBase64),
      ];
      if (trimmed != null && trimmed.isNotEmpty) {
        futures.add(prefs.setString(_kShopName, trimmed));
      } else {
        futures.add(prefs.remove(_kShopName));
      }
      await Future.wait(futures);
    } catch (_) {}
  }
}

final shopSettingsProvider =
    StateNotifierProvider<ShopSettingsNotifier, ShopSettings>((ref) {
  return ShopSettingsNotifier();
});
