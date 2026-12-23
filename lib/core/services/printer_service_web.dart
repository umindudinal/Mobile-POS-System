import 'printer_device.dart';

class PrinterService {
  static const bool isSupported = false;

  static Future<bool> isBluetoothEnabled() async => false;

  static Future<bool> isConnected() async => false;

  static Future<List<PrinterDevice>> getPairedPrinters() async => const [];

  static Future<bool> connect(String macAddress) async => false;

  static Future<bool> disconnect() async => false;

  static Future<bool> printBytes(List<int> bytes) async => false;
}
