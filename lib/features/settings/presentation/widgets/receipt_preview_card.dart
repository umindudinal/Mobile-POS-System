import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/l10n/app_language_provider.dart';
import '../../../../core/theme/app_theme.dart';

class SettingsSectionCard extends StatelessWidget {
  final String title;
  final String subtitle;
  final IconData icon;
  final List<Widget> children;

  const SettingsSectionCard({
    super.key,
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
                      if (subtitle.isNotEmpty)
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

class LiveReceiptPreviewCard extends ConsumerWidget {
  final String shopName;
  final String shopAddress;
  final String shopPhone;
  final String receiptFooter;
  final int paperWidthMm;
  final Uint8List? logoBytes;

  const LiveReceiptPreviewCard({
    super.key,
    required this.shopName,
    required this.shopAddress,
    required this.shopPhone,
    required this.receiptFooter,
    required this.paperWidthMm,
    this.logoBytes,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(appStringsProvider);
    final previewName =
        shopName.trim().isEmpty ? 'My Grocery Shop' : shopName.trim();
    final previewAddress = shopAddress.trim();
    final previewPhone = shopPhone.trim();
    final previewFooter = receiptFooter.trim();

    return SettingsSectionCard(
      title: s.t('Live Receipt Preview', 'බිල් පත්‍ර පෙරදසුන (Preview)'),
      subtitle: s.t(
        'How your printed receipt will look ($paperWidthMm mm)',
        'ඔබේ බිල් පත්‍රය print වන ආකාරය ($paperWidthMm mm)',
      ),
      icon: Icons.receipt_long_rounded,
      children: [
        Center(
          child: Container(
            width: paperWidthMm == 80 ? 300 : 250,
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 16),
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
                  if (logoBytes != null) ...[
                    Image.memory(
                      logoBytes!,
                      height: 56,
                      fit: BoxFit.contain,
                    ),
                    const SizedBox(height: 6),
                  ],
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
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}
