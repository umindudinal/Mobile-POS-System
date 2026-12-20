import 'package:flutter/material.dart';
import '../../core/theme/app_theme.dart';

class OfflineBanner extends StatelessWidget {
  const OfflineBanner({super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      decoration: const BoxDecoration(
        color: AppTheme.warningBg,
        border: Border(
          bottom: BorderSide(color: Color(0xFFFDE68A)),
        ),
      ),
      child: const Row(
        children: [
          Icon(Icons.wifi_off_rounded, size: 17, color: AppTheme.warningFg),
          SizedBox(width: 8),
          Expanded(
            child: Text(
              'Offline Mode — බිල් phone එකේ save වෙනවා. Internet ආවම Sync කරන්න.',
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
                color: AppTheme.warningFg,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
