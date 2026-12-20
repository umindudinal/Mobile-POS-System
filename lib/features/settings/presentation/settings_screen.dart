import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/theme/app_theme.dart';
import '../../../shared/widgets/primary_button.dart';
import '../../auth/providers/auth_provider.dart';
import '../providers/shop_settings_provider.dart';
import 'printer_setup_screen.dart';

class SettingsScreen extends ConsumerStatefulWidget {
  const SettingsScreen({super.key});

  @override
  ConsumerState<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends ConsumerState<SettingsScreen> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameCtrl;
  late final TextEditingController _addressCtrl;
  late final TextEditingController _phoneCtrl;
  late final TextEditingController _footerCtrl;

  late int _paperWidthMm;
  late bool _autoPrint;
  bool _hasEdited = false;
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    final settings = ref.read(shopSettingsProvider);
    _nameCtrl = TextEditingController(text: settings.shopName);
    _addressCtrl = TextEditingController(text: settings.shopAddress);
    _phoneCtrl = TextEditingController(text: settings.shopPhone);
    _footerCtrl = TextEditingController(text: settings.receiptFooter);
    _paperWidthMm = settings.paperWidthMm;
    _autoPrint = settings.autoPrintReceipt;
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _addressCtrl.dispose();
    _phoneCtrl.dispose();
    _footerCtrl.dispose();
    super.dispose();
  }

  void _syncFromState(ShopSettings next) {
    if (_hasEdited) return;
    _nameCtrl.text = next.shopName;
    _addressCtrl.text = next.shopAddress;
    _phoneCtrl.text = next.shopPhone;
    _footerCtrl.text = next.receiptFooter;
    setState(() {
      _paperWidthMm = next.paperWidthMm;
      _autoPrint = next.autoPrintReceipt;
    });
  }

  Future<void> _saveSettings() async {
    if (!_formKey.currentState!.validate() || _isSaving) return;

    setState(() => _isSaving = true);
    try {
      final updated = ShopSettings(
        shopName: _nameCtrl.text.trim(),
        shopAddress: _addressCtrl.text.trim(),
        shopPhone: _phoneCtrl.text.trim(),
        receiptFooter: _footerCtrl.text.trim(),
        paperWidthMm: _paperWidthMm,
        autoPrintReceipt: _autoPrint,
      );
      await ref.read(shopSettingsProvider.notifier).save(updated);

      if (mounted) {
        setState(() => _hasEdited = false);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            backgroundColor: AppTheme.primaryGreen,
            content: Text('Shop settings save කරන ලදී!'),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: AppTheme.dangerFg,
            content: Text('Settings save කරන්න බැරි වුණා: $e'),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  Future<void> _confirmSignOut() async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text(
          'Sign Out?',
          style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
        ),
        content: const Text(
          'Sign out වෙන්න කලින් ඔබේ බිල් ටික Cloud එකට Sync කරලා තියෙනවද කියලා බලන්න. දිගටම Sign Out වෙන්නද?',
          style: TextStyle(fontSize: 13.5, color: AppTheme.textSecondary),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: AppTheme.dangerFg,
            ),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Sign Out'),
          ),
        ],
      ),
    );

    if (confirm == true) {
      try {
        await ref.read(authServiceProvider).signOut();
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              backgroundColor: AppTheme.dangerFg,
              content: Text('Sign out failed: $e'),
            ),
          );
        }
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    ref.listen<ShopSettings>(shopSettingsProvider, (_, next) {
      _syncFromState(next);
    });

    final authUser = ref.watch(currentAuthUserProvider);
    final previewName = _nameCtrl.text.trim().isEmpty
        ? 'My Grocery Shop'
        : _nameCtrl.text.trim();
    final previewAddress = _addressCtrl.text.trim();
    final previewPhone = _phoneCtrl.text.trim();
    final previewFooter = _footerCtrl.text.trim();

    return Scaffold(
      appBar: AppBar(
        title: const Text('Shop Settings (කඩේ විස්තර)'),
      ),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
          children: [
            // Account & Security Card
            if (authUser != null) ...[
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Row(
                    children: [
                      Container(
                        width: 44,
                        height: 44,
                        decoration: BoxDecoration(
                          color: AppTheme.primaryLight,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: const Icon(
                          Icons.verified_user_rounded,
                          color: AppTheme.primaryGreen,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'Shop Account',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: AppTheme.textSecondary,
                              ),
                            ),
                            Text(
                              authUser.email.isNotEmpty
                                  ? authUser.email
                                  : 'Signed In',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 14.5,
                                fontWeight: FontWeight.w700,
                                color: AppTheme.textPrimary,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      OutlinedButton.icon(
                        onPressed: _confirmSignOut,
                        style: OutlinedButton.styleFrom(
                          foregroundColor: AppTheme.dangerFg,
                          side: const BorderSide(color: AppTheme.dangerFg),
                          minimumSize: const Size(0, 38),
                          padding: const EdgeInsets.symmetric(horizontal: 12),
                        ),
                        icon: const Icon(Icons.logout_rounded, size: 16),
                        label: const Text('Sign Out'),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 14),
            ],

            // Section 1: Shop Details
            _SettingsSectionCard(
              title: 'Shop Information',
              subtitle: 'බිල් පත්‍රයේ මුදුනේ print වන ඔබේ කඩේ විස්තර',
              icon: Icons.storefront_rounded,
              children: [
                TextFormField(
                  controller: _nameCtrl,
                  textCapitalization: TextCapitalization.words,
                  decoration: const InputDecoration(
                    labelText: 'Shop Name (කඩේ නම)',
                    hintText: 'e.g., Perera Super Grocery',
                    prefixIcon: Icon(Icons.store_outlined),
                  ),
                  validator: (v) => (v == null || v.trim().isEmpty)
                      ? 'කඩේ නම ඇතුළත් කරන්න'
                      : null,
                  onChanged: (_) => setState(() => _hasEdited = true),
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _addressCtrl,
                  textCapitalization: TextCapitalization.words,
                  decoration: const InputDecoration(
                    labelText: 'Address (ලිපිනය)',
                    hintText: 'e.g., No. 45, Main Street, Galle',
                    prefixIcon: Icon(Icons.location_on_outlined),
                  ),
                  onChanged: (_) => setState(() => _hasEdited = true),
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _phoneCtrl,
                  keyboardType: TextInputType.phone,
                  decoration: const InputDecoration(
                    labelText: 'Phone Number (දුරකථන අංකය)',
                    hintText: 'e.g., 077 123 4567',
                    prefixIcon: Icon(Icons.phone_outlined),
                  ),
                  onChanged: (_) => setState(() => _hasEdited = true),
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _footerCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Receipt Footer Message (බිල් පහළ පණිවිඩය)',
                    hintText: 'e.g., Thank you! Come again.',
                    prefixIcon: Icon(Icons.short_text_rounded),
                  ),
                  onChanged: (_) => setState(() => _hasEdited = true),
                ),
              ],
            ),

            const SizedBox(height: 14),

            // Section 2: Receipt & Printer Settings
            _SettingsSectionCard(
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
                      selected: _paperWidthMm == 58,
                      showCheckmark: false,
                      selectedColor: AppTheme.primaryGreen,
                      labelStyle: TextStyle(
                        fontWeight: FontWeight.w600,
                        color: _paperWidthMm == 58
                            ? Colors.white
                            : AppTheme.textPrimary,
                      ),
                      onSelected: (_) => setState(() {
                        _paperWidthMm = 58;
                        _hasEdited = true;
                      }),
                    ),
                    ChoiceChip(
                      label: const Text('80mm (Wide)'),
                      selected: _paperWidthMm == 80,
                      showCheckmark: false,
                      selectedColor: AppTheme.primaryGreen,
                      labelStyle: TextStyle(
                        fontWeight: FontWeight.w600,
                        color: _paperWidthMm == 80
                            ? Colors.white
                            : AppTheme.textPrimary,
                      ),
                      onSelected: (_) => setState(() {
                        _paperWidthMm = 80;
                        _hasEdited = true;
                      }),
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
                  value: _autoPrint,
                  activeTrackColor: AppTheme.primaryGreen,
                  onChanged: (val) => setState(() {
                    _autoPrint = val;
                    _hasEdited = true;
                  }),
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

            // Section 3: Live Receipt Preview
            _SettingsSectionCard(
              title: 'Live Receipt Preview',
              subtitle: 'ඔබේ බිල් පත්‍රය print වන ආකාරය ($_paperWidthMm mm)',
              icon: Icons.receipt_long_rounded,
              children: [
                Center(
                  child: Container(
                    width: _paperWidthMm == 80 ? 300 : 250,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 16,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xFFFCFBF7),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: AppTheme.borderSubtle),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.05),
                          blurRadius: 10,
                          offset: const Offset(0, 3),
                        ),
                      ],
                    ),
                    child: DefaultTextStyle(
                      style: const TextStyle(
                        fontFamily: 'monospace',
                        fontSize: 11,
                        color: Color(0xFF1F2937),
                        height: 1.4,
                      ),
                      child: Column(
                        children: [
                          Text(
                            previewName,
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              fontSize: 14.5,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          if (previewAddress.isNotEmpty)
                            Text(
                              previewAddress,
                              textAlign: TextAlign.center,
                            ),
                          if (previewPhone.isNotEmpty)
                            Text(
                              'Tel: $previewPhone',
                              textAlign: TextAlign.center,
                            ),
                          const Padding(
                            padding: EdgeInsets.symmetric(vertical: 6),
                            child: Divider(
                              height: 1,
                              color: Color(0xFF9CA3AF),
                            ),
                          ),
                          const Row(
                            children: [
                              Expanded(
                                child: Text(
                                  'Samba Rice 1kg',
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                              SizedBox(width: 8),
                              Text('220.00'),
                            ],
                          ),
                          const Row(
                            children: [
                              Expanded(
                                child: Text(
                                  'Sugar 0.5kg',
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                              SizedBox(width: 8),
                              Text('135.00'),
                            ],
                          ),
                          const Padding(
                            padding: EdgeInsets.symmetric(vertical: 6),
                            child: Divider(
                              height: 1,
                              color: Color(0xFF9CA3AF),
                            ),
                          ),
                          const Row(
                            children: [
                              Expanded(
                                child: Text(
                                  'TOTAL',
                                  style: TextStyle(fontWeight: FontWeight.w800),
                                ),
                              ),
                              SizedBox(width: 8),
                              Text(
                                'Rs. 355.00',
                                style: TextStyle(fontWeight: FontWeight.w800),
                              ),
                            ],
                          ),
                          if (previewFooter.isNotEmpty) ...[
                            const SizedBox(height: 10),
                            Text(
                              previewFooter,
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),

            const SizedBox(height: 20),

            PrimaryButton(
              label: 'Save Settings',
              icon: Icons.save_rounded,
              isLoading: _isSaving,
              onPressed: _saveSettings,
            ),
          ],
        ),
      ),
    );
  }
}

class _SettingsSectionCard extends StatelessWidget {
  final String title;
  final String subtitle;
  final IconData icon;
  final List<Widget> children;

  const _SettingsSectionCard({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.children,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(icon, size: 20, color: AppTheme.primaryGreen),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: const TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                          color: AppTheme.textPrimary,
                        ),
                      ),
                      Text(
                        subtitle,
                        style: const TextStyle(
                          fontSize: 12,
                          color: AppTheme.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            ...children,
          ],
        ),
      ),
    );
  }
}
