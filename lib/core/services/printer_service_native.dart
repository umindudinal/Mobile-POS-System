import 'package:print_bluetooth_thermal/print_bluetooth_thermal.dart';
import 'printer_device.dart';

class PrinterService {
  static const bool isSupported = true;

  static Future<bool> isBluetoothEnabled() async {
    return await PrintBluetoothThermal.bluetoothEnabled;
  }

  static Future<bool> isConnected() async {
    return await PrintBluetoothThermal.connectionStatus;
  }

  static Future<List<PrinterDevice>> getPairedPrinters() async {
    final devices = await PrintBluetoothThermal.pairedBluetooths;
    return devices
        .map((d) => PrinterDevice(name: d.name, macAddress: d.macAdress))
        .toList();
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
