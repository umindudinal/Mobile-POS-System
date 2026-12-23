class ParsedScaleBarcode {
  /// Two-digit scale prefix (e.g. '20'..'29').
  final String prefix;

  /// Five-digit PLU / item code as encoded in the barcode (e.g. '00101').
  final String pluCode;

  /// PLU code without leading zeros (e.g. '101') for flexible matching.
  final String pluCodeTrimmed;

  /// Weight in grams encoded in digits 8..12 (e.g. 750 for '00750').
  final int grams;

  const ParsedScaleBarcode({
    required this.prefix,
    required this.pluCode,
    required this.pluCodeTrimmed,
    required this.grams,
  });

  /// Converts the encoded gram weight into the product's selling unit.
  double quantityForUnit(String unit) {
    switch (unit.toLowerCase()) {
      case 'g':
        return grams.toDouble();
      case 'kg':
      case 'l':
      default:
        return grams / 1000.0;
    }
  }
}

/// Parses standard supermarket GS1 EAN-13 weight-embedded scale barcodes:
///
/// Format: `[20-29][5-digit PLU][5-digit grams][1 check digit]`
/// Example: `2000101007505` -> PLU `00101` (`101`), Weight `750g` (`0.75 kg`).
class ScaleBarcodeParser {
  static final _thirteenDigits = RegExp(r'^\d{13}$');

  /// Returns a [ParsedScaleBarcode] if [rawCode] is a valid 13-digit
  /// weight-embedded scale barcode with prefix `20`–`29` and positive weight.
  /// Returns `null` for standard product barcodes.
  static ParsedScaleBarcode? parse(String rawCode) {
    final code = rawCode.trim();
    if (!_thirteenDigits.hasMatch(code)) return null;

    final prefixNum = int.parse(code.substring(0, 2));
    if (prefixNum < 20 || prefixNum > 29) return null;

    if (!_hasValidEan13Checksum(code)) return null;

    final pluCode = code.substring(2, 7);
    final grams = int.parse(code.substring(7, 12));
    if (grams <= 0) return null;

    final trimmed = pluCode.replaceFirst(RegExp(r'^0+'), '');

    return ParsedScaleBarcode(
      prefix: code.substring(0, 2),
      pluCode: pluCode,
      pluCodeTrimmed: trimmed.isEmpty ? '0' : trimmed,
      grams: grams,
    );
  }

  /// Generates a valid EAN-13 check digit for a 12-digit payload.
  static int computeEan13CheckDigit(String first12Digits) {
    var sum = 0;
    for (var i = 0; i < 12; i++) {
      final digit = first12Digits.codeUnitAt(i) - 48;
      sum += (i % 2 == 0) ? digit : digit * 3;
    }
    return (10 - (sum % 10)) % 10;
  }

  static bool _hasValidEan13Checksum(String code13) {
    final expected = computeEan13CheckDigit(code13.substring(0, 12));
    final actual = code13.codeUnitAt(12) - 48;
    return expected == actual;
  }
}
