import 'package:intl/intl.dart';
import 'package:uuid/uuid.dart';

class BillNumberGenerator {
  static String generate({String devicePrefix = 'POS1'}) {
    final datePart = DateFormat('yyyyMMdd').format(DateTime.now());
    final shortId = const Uuid().v4().substring(0, 4).toUpperCase();
    return '$devicePrefix-$datePart-$shortId';
  }
}