import 'dart:convert';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import '../../../core/l10n/app_language_provider.dart';
import '../../../core/theme/app_theme.dart';
import '../../../shared/widgets/owner_lock_gate.dart';
import '../../../shared/widgets/primary_button.dart';
import '../providers/shop_settings_provider.dart';
import 'widgets/receipt_preview_card.dart';

class ShopProfileSettingsScreen extends ConsumerStatefulWidget {
  const ShopProfileSettingsScreen({super.key});

  @override
  ConsumerState<ShopProfileSettingsScreen> createState() =>
      _ShopProfileSettingsScreenState();
}

class _ShopProfileSettingsScreenState
    extends ConsumerState<ShopProfileSettingsScreen> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameCtrl;
  late final TextEditingController _addressCtrl;
  late final TextEditingController _phoneCtrl;
  late final TextEditingController _footerCtrl;

  String? _logoBase64;
  Uint8List? _logoBytes;
  bool _hasEdited = false;
  bool _isSaving = false;
  bool _isPickingLogo = false;

  @override
  void initState() {
    super.initState();
    final settings = ref.read(shopSettingsProvider);
    _nameCtrl = TextEditingController(text: settings.shopName);
    _addressCtrl = TextEditingController(text: settings.shopAddress);
    _phoneCtrl = TextEditingController(text: settings.shopPhone);
    _footerCtrl = TextEditingController(text: settings.receiptFooter);
    _logoBase64 = settings.logoBase64;
    _logoBytes = settings.logoBytes;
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
      _logoBase64 = next.logoBase64;
      _logoBytes = next.logoBytes;
    });
  }

  Future<void> _pickLogo() async {
    if (_isPickingLogo) return;
    final s = ref.read(appStringsProvider);
    setState(() => _isPickingLogo = true);
    try {
      final picker = ImagePicker();
      final picked = await picker.pickImage(
        source: ImageSource.gallery,
        maxWidth: 600,
        maxHeight: 600,
      );
      if (picked == null) return;

      final rawBytes = await picked.readAsBytes();
      final encoded = ShopSettings.encodeOptimizedLogo(rawBytes);
      if (encoded == null) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              backgroundColor: AppTheme.dangerFg,
              content: Text(
                s.t(
                  'Could not read the selected image file.',
                  'තෝරපු image file එක කියවන්න බැරි වුණා.',
                ),
              ),
            ),
          );
        }
        return;
      }

      if (mounted) {
        setState(() {
          _logoBase64 = encoded;
          _logoBytes = base64Decode(encoded);
          _hasEdited = true;
        });
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: AppTheme.dangerFg,
            content: Text('${s.t('Failed to pick logo', 'Logo තෝරන්න බැරි වුණා')}: $e'),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isPickingLogo = false);
    }
  }

  void _removeLogo() {
    setState(() {
      _logoBase64 = null;
      _logoBytes = null;
      _hasEdited = true;
    });
  }

  Future<void> _saveProfile() async {
    if (!_formKey.currentState!.validate() || _isSaving) return;
    final s = ref.read(appStringsProvider);

    setState(() => _isSaving = true);
    try {
      final current = ref.read(shopSettingsProvider);
      final updated = current.copyWith(
        shopName: _nameCtrl.text.trim(),
        shopAddress: _addressCtrl.text.trim(),
        shopPhone: _phoneCtrl.text.trim(),
        receiptFooter: _footerCtrl.text.trim(),
        logoBase64: _logoBase64,
        clearLogo: _logoBase64 == null,
      );
      await ref.read(shopSettingsProvider.notifier).save(updated);

      if (mounted) {
        setState(() => _hasEdited = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: AppTheme.primaryGreen,
            content: Text(
              s.t('Shop profile saved!', 'කඩේ විස්තර save කරන ලදී!'),
            ),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: AppTheme.dangerFg,
            content: Text(
              '${s.t('Could not save profile', 'විස්තර save කරන්න බැරි වුණා')}: $e',
            ),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    ref.listen<ShopSettings>(shopSettingsProvider, (_, next) {
      _syncFromState(next);
    });

    final s = ref.watch(appStringsProvider);
    final settings = ref.watch(shopSettingsProvider);

    return Scaffold(
      appBar: AppBar(
        title: Text(s.shopProfileTitle),
        actions: const [
          OwnerLockActionButton(),
        ],
      ),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
          children: [
            SettingsSectionCard(
              title: s.t('Shop Information & Logo', 'කඩේ විස්තර සහ Logo'),
              subtitle: s.t(
                'Printed at the top of your customer receipts',
                'බිල් පත්‍රයේ මුදුනේ print වන ඔබේ කඩේ විස්තර සහ Logo එක',
              ),
              icon: Icons.storefront_rounded,
              children: [
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: AppTheme.surfaceBg,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: AppTheme.borderSubtle),
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: 64,
                        height: 64,
                        clipBehavior: Clip.antiAlias,
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: AppTheme.borderSubtle),
                        ),
                        child: _logoBytes != null
                            ? Image.memory(
                                _logoBytes!,
                                fit: BoxFit.contain,
                              )
                            : const Icon(
                                Icons.add_photo_alternate_outlined,
                                size: 28,
                                color: AppTheme.textSecondary,
                              ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              s.t('Shop Logo', 'බිල් Logo එක'),
                              style: const TextStyle(
                                fontSize: 13.5,
                                fontWeight: FontWeight.w700,
                                color: AppTheme.textPrimary,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              s.t(
                                'Choose a logo to appear at the top of receipts',
                                'බිල් පත්‍රයේ උඩින්ම පෙන්වන logo එක තෝරන්න',
                              ),
                              style: const TextStyle(
                                fontSize: 11.5,
                                color: AppTheme.textSecondary,
                              ),
                            ),
                            const SizedBox(height: 8),
                            Wrap(
                              spacing: 8,
                              runSpacing: 6,
                              children: [
                                SizedBox(
                                  height: 34,
                                  child: FilledButton.tonalIcon(
                                    onPressed:
                                        _isPickingLogo ? null : _pickLogo,
                                    style: FilledButton.styleFrom(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 12,
                                      ),
                                      minimumSize: Size.zero,
                                      backgroundColor: AppTheme.primaryLight,
                                      foregroundColor: AppTheme.primaryDark,
                                    ),
                                    icon: _isPickingLogo
                                        ? const SizedBox(
                                            width: 14,
                                            height: 14,
                                            child: CircularProgressIndicator(
                                              strokeWidth: 2,
                                            ),
                                          )
                                        : const Icon(
                                            Icons.upload_rounded,
                                            size: 16,
                                          ),
                                    label: Text(
                                      _logoBytes != null
                                          ? s.t('Change Logo', 'Logo වෙනස් කරන්න')
                                          : s.t('Choose Logo', 'Logo තෝරන්න'),
                                      style: const TextStyle(
                                        fontSize: 12.5,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ),
                                ),
                                if (_logoBytes != null)
                                  SizedBox(
                                    height: 34,
                                    child: OutlinedButton(
                                      onPressed: _removeLogo,
                                      style: OutlinedButton.styleFrom(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 10,
                                        ),
                                        minimumSize: Size.zero,
                                        foregroundColor: AppTheme.dangerFg,
                                        side: const BorderSide(
                                          color: AppTheme.dangerFg,
                                        ),
                                      ),
                                      child: Text(
                                        s.t('Remove', 'ඉවත් කරන්න'),
                                        style: const TextStyle(fontSize: 12),
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
                TextFormField(
                  controller: _nameCtrl,
                  textCapitalization: TextCapitalization.words,
                  decoration: InputDecoration(
                    labelText: s.t('Shop Name', 'කඩේ නම'),
                    hintText: 'e.g., Perera Super Grocery',
                    prefixIcon: const Icon(Icons.store_outlined),
                  ),
                  validator: (v) => (v == null || v.trim().isEmpty)
                      ? s.t('Enter shop name', 'කඩේ නම ඇතුළත් කරන්න')
                      : null,
                  onChanged: (_) => setState(() => _hasEdited = true),
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _addressCtrl,
                  textCapitalization: TextCapitalization.words,
                  decoration: InputDecoration(
                    labelText: s.t('Address', 'ලිපිනය'),
                    hintText: 'e.g., No. 45, Main Street, Galle',
                    prefixIcon: const Icon(Icons.location_on_outlined),
                  ),
                  onChanged: (_) => setState(() => _hasEdited = true),
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _phoneCtrl,
                  keyboardType: TextInputType.phone,
                  decoration: InputDecoration(
                    labelText: s.t('Phone Number', 'දුරකථන අංකය'),
                    hintText: 'e.g., 077 123 4567',
                    prefixIcon: const Icon(Icons.phone_outlined),
                  ),
                  onChanged: (_) => setState(() => _hasEdited = true),
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _footerCtrl,
                  decoration: InputDecoration(
                    labelText: s.t('Receipt Footer Message', 'බිල් පහළ පණිවිඩය'),
                    hintText: 'e.g., Thank you! Come again.',
                    prefixIcon: const Icon(Icons.short_text_rounded),
                  ),
                  onChanged: (_) => setState(() => _hasEdited = true),
                ),
              ],
            ),
            const SizedBox(height: 14),
            LiveReceiptPreviewCard(
              shopName: _nameCtrl.text,
              shopAddress: _addressCtrl.text,
              shopPhone: _phoneCtrl.text,
              receiptFooter: _footerCtrl.text,
              paperWidthMm: settings.paperWidthMm,
              logoBytes: _logoBytes,
            ),
            const SizedBox(height: 20),
            PrimaryButton(
              label: s.t('Save Profile', 'විස්තර සුරකින්න'),
              icon: Icons.save_rounded,
              isLoading: _isSaving,
              onPressed: _saveProfile,
            ),
          ],
        ),
      ),
    );
  }
}
