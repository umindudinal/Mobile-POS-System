import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/theme/app_theme.dart';
import '../../../shared/widgets/owner_lock_gate.dart';
import '../providers/shop_settings_provider.dart';
import 'printer_setup_screen.dart';
import 'widgets/receipt_preview_card.dart';

class GeneralPrinterSettingsScreen extends ConsumerWidget {
  const GeneralPrinterSettingsScreen({super.key});

  Future<void> _updatePaperSize(
    BuildContext context,
    WidgetRef ref,
    ShopSettings current,
    int paperWidthMm,
  ) async {
    if (current.paperWidthMm == paperWidthMm) return;
    await ref
        .read(shopSettingsProvider.notifier)
        .save(current.copyWith(paperWidthMm: paperWidthMm));
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          duration: const Duration(seconds: 2),
          backgroundColor: AppTheme.primaryGreen,
          content: Text('Paper size ${paperWidthMm}mm ලෙස save කළා.'),
        ),
      );
    }
  }

  Future<void> _toggleAutoPrint(
    WidgetRef ref,
    ShopSettings current,
    bool autoPrint,
  ) async {
    await ref
        .read(shopSettingsProvider.notifier)
        .save(current.copyWith(autoPrintReceipt: autoPrint));
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(shopSettingsProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('General & Printer'),
        actions: const [
          OwnerLockActionButton(),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
        children: [
          SettingsSectionCard(
            title: 'Receipt & Printer',
            subtitle: 'Thermal printer paper size සහ printing සැකසුම්',
            icon: Icons.print_rounded,
            children: [
              const Text(
                'Thermal Paper Size',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: AppTheme.textSecondary,
                ),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 10,
                runSpacing: 8,
                children: [
                  ChoiceChip(
                    label: const Text('58mm (Standard)'),
                    selected: settings.paperWidthMm == 58,
                    showCheckmark: false,
                    selectedColor: AppTheme.primaryGreen,
                    labelStyle: TextStyle(
                      fontWeight: FontWeight.w600,
                      color: settings.paperWidthMm == 58
                          ? Colors.white
                          : AppTheme.textPrimary,
                    ),
                    onSelected: (_) =>
                        _updatePaperSize(context, ref, settings, 58),
                  ),
                  ChoiceChip(
                    label: const Text('80mm (Wide)'),
                    selected: settings.paperWidthMm == 80,
                    showCheckmark: false,
                    selectedColor: AppTheme.primaryGreen,
                    labelStyle: TextStyle(
                      fontWeight: FontWeight.w600,
                      color: settings.paperWidthMm == 80
                          ? Colors.white
                          : AppTheme.textPrimary,
                    ),
                    onSelected: (_) =>
                        _updatePaperSize(context, ref, settings, 80),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text(
                  'Auto-Print on Checkout',
                  style: TextStyle(
                    fontSize: 14.5,
                    fontWeight: FontWeight.w600,
                    color: AppTheme.textPrimary,
                  ),
                ),
                subtitle: const Text(
                  'බිල් save කළ ගමන් printer එකට යවන්න',
                  style: TextStyle(
                    fontSize: 12,
                    color: AppTheme.textSecondary,
                  ),
                ),
                value: settings.autoPrintReceipt,
                activeTrackColor: AppTheme.primaryGreen,
                onChanged: (val) => _toggleAutoPrint(ref, settings, val),
              ),
              const Divider(height: 20),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: Container(
                  width: 42,
                  height: 42,
                  decoration: BoxDecoration(
                    color: AppTheme.primaryLight,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Icon(
                    Icons.bluetooth_connected_rounded,
                    color: AppTheme.primaryGreen,
                  ),
                ),
                title: const Text(
                  'Bluetooth Printer Setup',
                  style: TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 14.5,
                  ),
                ),
                subtitle: const Text(
                  'Printer connect කිරීම සහ Test Print',
                  style: TextStyle(
                    fontSize: 12,
                    color: AppTheme.textSecondary,
                  ),
                ),
                trailing: const Icon(
                  Icons.chevron_right_rounded,
                  color: AppTheme.textSecondary,
                ),
                onTap: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => const PrinterSetupScreen(),
                    ),
                  );
                },
              ),
            ],
          ),
          const SizedBox(height: 14),
          LiveReceiptPreviewCard(
            shopName: settings.shopName,
            shopAddress: settings.shopAddress,
            shopPhone: settings.shopPhone,
            receiptFooter: settings.receiptFooter,
            paperWidthMm: settings.paperWidthMm,
            logoBytes: settings.logoBytes,
          ),
        ],
      ),
    );
  }
}
