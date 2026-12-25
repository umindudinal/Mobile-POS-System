import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/l10n/app_language_provider.dart';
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
    final s = ref.read(appStringsProvider);
    await ref
        .read(shopSettingsProvider.notifier)
        .save(current.copyWith(paperWidthMm: paperWidthMm));
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          duration: const Duration(seconds: 2),
          backgroundColor: AppTheme.primaryGreen,
          content: Text(
            s.t(
              'Paper size saved as ${paperWidthMm}mm.',
              'Paper size ${paperWidthMm}mm ලෙස save කළා.',
            ),
          ),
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

  Future<void> _changeLanguage(
    BuildContext context,
    WidgetRef ref,
    AppLanguage next,
  ) async {
    final current = ref.read(appLanguageProvider);
    if (current == next) return;
    await ref.read(appLanguageProvider.notifier).setLanguage(next);
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          duration: const Duration(seconds: 2),
          backgroundColor: AppTheme.primaryGreen,
          content: Text(
            next == AppLanguage.si
                ? 'භාෂාව සිංහල ලෙස වෙනස් කළා!'
                : 'Language switched to English!',
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(appStringsProvider);
    final language = ref.watch(appLanguageProvider);
    final settings = ref.watch(shopSettingsProvider);

    return Scaffold(
      appBar: AppBar(
        title: Text(s.generalPrinterTitle),
        actions: const [
          OwnerLockActionButton(),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
        children: [
          // Language Switcher Card
          SettingsSectionCard(
            title: s.languageTitle,
            subtitle: s.languageSubtitle,
            icon: Icons.translate_rounded,
            children: [
              SizedBox(
                width: double.infinity,
                child: SegmentedButton<AppLanguage>(
                  segments: const [
                    ButtonSegment(
                      value: AppLanguage.en,
                      label: Text('English'),
                      icon: Icon(Icons.language_rounded, size: 17),
                    ),
                    ButtonSegment(
                      value: AppLanguage.si,
                      label: Text('සිංහල'),
                      icon: Icon(Icons.translate_rounded, size: 17),
                    ),
                  ],
                  selected: {language},
                  showSelectedIcon: false,
                  onSelectionChanged: (sel) =>
                      _changeLanguage(context, ref, sel.first),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          SettingsSectionCard(
            title: s.t('Receipt & Printer', 'බිල් සහ Printer'),
            subtitle: s.t(
              'Thermal printer paper width and printing options',
              'Thermal printer paper size සහ printing සැකසුම්',
            ),
            icon: Icons.print_rounded,
            children: [
              Text(
                s.t('Thermal Paper Size', 'Thermal Paper ප්‍රමාණය'),
                style: const TextStyle(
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
                    label: Text(s.t('58mm (Standard)', '58mm (සාමාන්‍ය)')),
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
                    label: Text(s.t('80mm (Wide)', '80mm (පළල්)')),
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
                title: Text(
                  s.t('Auto-Print on Checkout', 'බිල් දැමූ ගමන් Auto-Print'),
                  style: const TextStyle(
                    fontSize: 14.5,
                    fontWeight: FontWeight.w600,
                    color: AppTheme.textPrimary,
                  ),
                ),
                subtitle: Text(
                  s.t(
                    'Automatically send receipt to printer after saving a bill',
                    'බිල් save කළ ගමන් printer එකට යවන්න',
                  ),
                  style: const TextStyle(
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
                title: Text(
                  s.t('Bluetooth Printer Setup', 'Bluetooth Printer සැකසුම'),
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 14.5,
                  ),
                ),
                subtitle: Text(
                  s.t(
                    'Connect thermal printer and run a test print',
                    'Printer connect කිරීම සහ Test Print',
                  ),
                  style: const TextStyle(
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
