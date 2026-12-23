import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/services/printer_service.dart';
import '../../../core/services/receipt_builder.dart';
import '../../../core/theme/app_theme.dart';
import '../../billing/providers/cart_provider.dart';
import '../providers/shop_settings_provider.dart';

class PrinterSetupScreen extends ConsumerStatefulWidget {
  const PrinterSetupScreen({super.key});

  @override
  ConsumerState<PrinterSetupScreen> createState() => _PrinterSetupScreenState();
}

class _PrinterSetupScreenState extends ConsumerState<PrinterSetupScreen> {
  List<PrinterDevice> _devices = [];
  bool _isLoading = false;
  bool _isTestingPrint = false;
  bool _bluetoothEnabled = true;
  bool _isConnected = false;
  String? _connectedMac;
  String? _connectedName;

  @override
  void initState() {
    super.initState();
    _loadPrinters();
  }

  Future<void> _loadPrinters() async {
    if (!PrinterService.isSupported) {
      if (mounted) {
        setState(() {
          _bluetoothEnabled = false;
          _isConnected = false;
          _devices = [];
          _isLoading = false;
        });
      }
      return;
    }

    setState(() => _isLoading = true);
    final enabled = await PrinterService.isBluetoothEnabled();
    final connected = await PrinterService.isConnected();

    if (!enabled) {
      if (mounted) {
        setState(() {
          _bluetoothEnabled = false;
          _isLoading = false;
          _isConnected = false;
          _devices = [];
        });
      }
      return;
    }

    final devices = await PrinterService.getPairedPrinters();
    if (mounted) {
      setState(() {
        _bluetoothEnabled = true;
        _devices = devices;
        _isConnected = connected;
        _isLoading = false;
      });
    }
  }

  Future<void> _connectToPrinter(PrinterDevice device) async {
    setState(() => _isLoading = true);
    final success = await PrinterService.connect(device.macAddress);

    if (mounted) {
      setState(() {
        _isLoading = false;
        _isConnected = success;
        _connectedMac = success ? device.macAddress : null;
        _connectedName = success ? device.name : null;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: success ? AppTheme.primaryGreen : AppTheme.dangerFg,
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
        _connectedName = null;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Printer disconnected')),
      );
    }
  }

  Future<void> _printTestReceipt() async {
    if (_isTestingPrint) return;
    setState(() => _isTestingPrint = true);

    try {
      final shopSettings = ref.read(shopSettingsProvider);
      final bytes = await ReceiptBuilder.buildGroceryReceipt(
        shopName: shopSettings.shopName,
        shopAddress: shopSettings.shopAddress,
        shopPhone: shopSettings.shopPhone,
        billNumber: 'TEST-001',
        items: const [
          CartItem(
            productId: 'test',
            name: 'Test Item (Samba Rice)',
            unit: 'kg',
            unitPrice: 220.0,
            costPrice: 190.0,
            qty: 1.0,
          ),
        ],
        subtotal: 220.0,
        discount: 0.0,
        totalAmount: 220.0,
        paidAmount: 250.0,
        paymentMethod: 'cash',
        footerMessage: shopSettings.receiptFooter,
        paperSize: shopSettings.paperSize,
        logoBytes: shopSettings.logoBytes,
      );
      final printed = await PrinterService.printBytes(bytes);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor:
                printed ? AppTheme.primaryGreen : AppTheme.dangerFg,
            content: Text(
              printed
                  ? 'Test receipt sent to printer!'
                  : 'Print කරන්න බැරි වුණා. Printer connection පරීක්ෂා කරන්න.',
            ),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isTestingPrint = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final shopSettings = ref.watch(shopSettingsProvider);
    return Scaffold(
      appBar: AppBar(
        title: const Text('Bluetooth Printer'),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh_rounded),
            tooltip: 'Refresh Printers',
            onPressed: _isLoading ? null : _loadPrinters,
          ),
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                // Connection Status Card
                Container(
                  padding: const EdgeInsets.all(18),
                  decoration: BoxDecoration(
                    color: !_bluetoothEnabled
                        ? AppTheme.warningBg
                        : _isConnected
                            ? AppTheme.primaryLight
                            : Colors.white,
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(
                      color: !_bluetoothEnabled
                          ? const Color(0xFFFCD34D)
                          : _isConnected
                              ? AppTheme.primaryGreen.withValues(alpha: 0.4)
                              : AppTheme.borderSubtle,
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Container(
                            width: 46,
                            height: 46,
                            decoration: BoxDecoration(
                              color: !_bluetoothEnabled
                                  ? Colors.white
                                  : _isConnected
                                      ? AppTheme.primaryGreen
                                      : AppTheme.surfaceBg,
                              borderRadius: BorderRadius.circular(14),
                            ),
                            child: Icon(
                              !_bluetoothEnabled
                                  ? Icons.bluetooth_disabled_rounded
                                  : _isConnected
                                      ? Icons.print_rounded
                                      : Icons.bluetooth_searching_rounded,
                              color: !_bluetoothEnabled
                                  ? AppTheme.warningFg
                                  : _isConnected
                                      ? Colors.white
                                      : AppTheme.textSecondary,
                            ),
                          ),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  !PrinterService.isSupported
                                      ? 'Web Browser Mode'
                                      : !_bluetoothEnabled
                                          ? 'Bluetooth OFF'
                                          : _isConnected
                                              ? 'Printer Connected'
                                              : 'No Printer Connected',
                                  style: TextStyle(
                                    fontSize: 16,
                                    fontWeight: FontWeight.w800,
                                    color: !PrinterService.isSupported ||
                                            !_bluetoothEnabled
                                        ? AppTheme.warningFg
                                        : _isConnected
                                            ? AppTheme.primaryDark
                                            : AppTheme.textPrimary,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  !PrinterService.isSupported
                                      ? 'Bluetooth thermal printing වැඩ කරන්නේ Android / Windows app එකේ පමණි.'
                                      : !_bluetoothEnabled
                                          ? 'කරුණාකර phone එකේ Bluetooth ON කරලා Refresh ඔබන්න.'
                                          : _isConnected
                                              ? (_connectedName ??
                                                  'Ready to print ${shopSettings.paperWidthMm}mm receipts')
                                              : 'පහත Paired list එකෙන් ඔබේ thermal printer එක තෝරන්න.',
                                  style: const TextStyle(
                                    fontSize: 12.5,
                                    color: AppTheme.textSecondary,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      if (_isConnected) ...[
                        const SizedBox(height: 14),
                        Row(
                          children: [
                            Expanded(
                              child: FilledButton.icon(
                                onPressed:
                                    _isTestingPrint ? null : _printTestReceipt,
                                icon: _isTestingPrint
                                    ? const SizedBox(
                                        width: 16,
                                        height: 16,
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2,
                                          color: Colors.white,
                                        ),
                                      )
                                    : const Icon(Icons.receipt_long_rounded,
                                        size: 18),
                                label: const Text('Test Print'),
                              ),
                            ),
                            const SizedBox(width: 10),
                            OutlinedButton(
                              onPressed: _disconnect,
                              style: OutlinedButton.styleFrom(
                                foregroundColor: AppTheme.dangerFg,
                                side: const BorderSide(
                                  color: AppTheme.dangerFg,
                                ),
                              ),
                              child: const Text('Disconnect'),
                            ),
                          ],
                        ),
                      ],
                    ],
                  ),
                ),

                const SizedBox(height: 20),

                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text(
                      'Paired Bluetooth Devices',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                        color: AppTheme.textPrimary,
                      ),
                    ),
                    Text(
                      '${_devices.length} found',
                      style: const TextStyle(
                        fontSize: 12.5,
                        color: AppTheme.textSecondary,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),

                if (_devices.isEmpty)
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(20),
                      child: Column(
                        children: [
                          Container(
                            width: 56,
                            height: 56,
                            decoration: BoxDecoration(
                              color: AppTheme.surfaceBg,
                              borderRadius: BorderRadius.circular(16),
                            ),
                            child: const Icon(
                              Icons.print_disabled_outlined,
                              size: 28,
                              color: AppTheme.textSecondary,
                            ),
                          ),
                          const SizedBox(height: 12),
                          const Text(
                            'Paired Printers හමුවුණේ නෑ',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                              color: AppTheme.textPrimary,
                            ),
                          ),
                          const SizedBox(height: 8),
                          const Text(
                            '1. Thermal printer එක ON කරන්න.\n'
                            '2. Phone Settings → Bluetooth වෙත ගොස් printer එක pair කරන්න.\n'
                            '3. නැවත මෙහි පැමිණ Refresh ඔබන්න.',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 13,
                              color: AppTheme.textSecondary,
                              height: 1.5,
                            ),
                          ),
                          const SizedBox(height: 16),
                          OutlinedButton.icon(
                            onPressed: _loadPrinters,
                            icon: const Icon(Icons.refresh_rounded, size: 18),
                            label: const Text('Refresh Devices'),
                          ),
                        ],
                      ),
                    ),
                  )
                else
                  ..._devices.map((device) {
                    final isThisConnected =
                        _isConnected && _connectedMac == device.macAddress;
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: Card(
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16),
                          side: BorderSide(
                            color: isThisConnected
                                ? AppTheme.primaryGreen
                                : AppTheme.borderSubtle,
                            width: isThisConnected ? 1.6 : 1,
                          ),
                        ),
                        child: ListTile(
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 6,
                          ),
                          leading: Container(
                            width: 44,
                            height: 44,
                            decoration: BoxDecoration(
                              color: isThisConnected
                                  ? AppTheme.primaryLight
                                  : AppTheme.surfaceBg,
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Icon(
                              Icons.print_rounded,
                              color: isThisConnected
                                  ? AppTheme.primaryGreen
                                  : AppTheme.textSecondary,
                            ),
                          ),
                          title: Text(
                            device.name,
                            style: const TextStyle(
                              fontWeight: FontWeight.w700,
                              fontSize: 15,
                            ),
                          ),
                          subtitle: Text(
                            device.macAddress,
                            style: const TextStyle(
                              fontSize: 12,
                              color: AppTheme.textSecondary,
                            ),
                          ),
                          trailing: isThisConnected
                              ? Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 6,
                                  ),
                                  decoration: BoxDecoration(
                                    color: AppTheme.primaryLight,
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                  child: const Text(
                                    'Connected',
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w700,
                                      color: AppTheme.primaryGreen,
                                    ),
                                  ),
                                )
                              : FilledButton(
                                  onPressed: () => _connectToPrinter(device),
                                  style: FilledButton.styleFrom(
                                    minimumSize: const Size(0, 38),
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 14,
                                    ),
                                  ),
                                  child: const Text('Connect'),
                                ),
                        ),
                      ),
                    );
                  }),
              ],
            ),
    );
  }
}
