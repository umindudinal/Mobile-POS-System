import 'package:flutter/material.dart';
import 'package:print_bluetooth_thermal/print_bluetooth_thermal.dart';
import '../../../core/services/printer_service.dart';

class PrinterSetupScreen extends StatefulWidget {
  const PrinterSetupScreen({super.key});

  @override
  State<PrinterSetupScreen> createState() => _PrinterSetupScreenState();
}

class _PrinterSetupScreenState extends State<PrinterSetupScreen> {
  List<BluetoothInfo> _devices = [];
  bool _isLoading = false;
  bool _isConnected = false;
  String? _connectedMac;

  @override
  void initState() {
    super.initState();
    _loadPrinters();
  }

  Future<void> _loadPrinters() async {
    setState(() => _isLoading = true);
    final enabled = await PrinterService.isBluetoothEnabled();
    final connected = await PrinterService.isConnected();

    if (!enabled) {
      if (mounted) {
        setState(() {
          _isLoading = false;
          _isConnected = false;
          _devices = [];
        });
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('කරුණාකර phone එකේ Bluetooth ON කරන්න.')),
        );
      }
      return;
    }

    final devices = await PrinterService.getPairedPrinters();
    if (mounted) {
      setState(() {
        _devices = devices;
        _isConnected = connected;
        _isLoading = false;
      });
    }
  }

  Future<void> _connectToPrinter(BluetoothInfo device) async {
    setState(() => _isLoading = true);
    final success = await PrinterService.connect(device.macAdress);

    if (mounted) {
      setState(() {
        _isLoading = false;
        _isConnected = success;
        _connectedMac = success ? device.macAdress : null;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            success
                ? 'Connected: ${device.name}'
                : 'Connect වෙන්න බැරි වුණා: ${device.name}',
          ),
        ),
      );
    }
  }

  Future<void> _disconnect() async {
    await PrinterService.disconnect();
    if (mounted) {
      setState(() {
        _isConnected = false;
        _connectedMac = null;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Bluetooth Printer'),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            tooltip: 'Refresh Printers',
            onPressed: _loadPrinters,
          ),
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _devices.isEmpty
              ? const Center(
                  child: Padding(
                    padding: EdgeInsets.all(24),
                    child: Text(
                      'Paired printers හමුවුණේ නෑ.\nPhone Settings -> Bluetooth වලින් printer එක pair කරලා Refresh ඔබන්න.',
                      textAlign: TextAlign.center,
                    ),
                  ),
                )
              : ListView.builder(
                  itemCount: _devices.length,
                  itemBuilder: (context, index) {
                    final device = _devices[index];
                    final isThisConnected =
                        _isConnected && _connectedMac == device.macAdress;

                    return ListTile(
                      leading: Icon(
                        Icons.print,
                        color: isThisConnected ? Colors.green : Colors.grey,
                      ),
                      title: Text(device.name),
                      subtitle: Text(device.macAdress),
                      trailing: isThisConnected
                          ? TextButton(
                              onPressed: _disconnect,
                              child: const Text(
                                'Disconnect',
                                style: TextStyle(color: Colors.red),
                              ),
                            )
                          : FilledButton(
                              onPressed: () => _connectToPrinter(device),
                              child: const Text('Connect'),
                            ),
                    );
                  },
                ),
    );
  }
}