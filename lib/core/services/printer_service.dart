import 'package:print_bluetooth_thermal/print_bluetooth_thermal.dart';

class PrinterService {
  static Future<bool> isBluetoothEnabled() async {
    return await PrintBluetoothThermal.bluetoothEnabled;
  }

  static Future<bool> isConnected() async {
    return await PrintBluetoothThermal.connectionStatus;
  }

  static Future<List<BluetoothInfo>> getPairedPrinters() async {
    return await PrintBluetoothThermal.pairedBluetooths;
  }

  static Future<bool> connect(String macAddress) async {
    return await PrintBluetoothThermal.connect(macPrinterAddress: macAddress);
  }

  static Future<bool> disconnect() async {
    return await PrintBluetoothThermal.disconnect;
  }

  static Future<bool> printBytes(List<int> bytes) async {
    final connected = await isConnected();
    if (!connected) return false;
    return await PrintBluetoothThermal.writeBytes(bytes);
  }
}