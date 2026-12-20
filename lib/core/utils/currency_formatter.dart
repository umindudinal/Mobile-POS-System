import 'package:intl/intl.dart';

class CurrencyFormatter {
  static final _format = NumberFormat('#,##0.00', 'en_US');

  static String format(double amount) {
    return 'Rs. ${_format.format(amount)}';
  }
}