import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/l10n/app_language_provider.dart';
import '../../../core/theme/app_theme.dart';
import '../../../shared/widgets/pin_pad_dialog.dart';
import '../../../shared/widgets/staff_switcher_sheet.dart';
import '../../settings/providers/owner_pin_provider.dart';
import '../../settings/providers/shop_settings_provider.dart';
import '../../settings/providers/staff_cashiers_provider.dart';

/// Post-login / shift-start screen where the user chooses whether they are
/// signing in as the **Owner** (with Owner PIN) or a specific **Cashier**
/// (with that Cashier's 4-digit PIN).
class RoleSelectionScreen extends ConsumerWidget {
  const RoleSelectionScreen({super.key});

  String _initials(String name) {
    final parts = name.trim().split(RegExp(r'\s+'));
    if (parts.isEmpty || parts.first.isEmpty) return '?';
    if (parts.length == 1) return parts.first[0].toUpperCase();
    return '${parts.first[0]}${parts[1][0]}'.toUpperCase();
  }

  Future<void> _signInAsOwner(BuildContext context, WidgetRef ref) async {
    final s = ref.read(appStringsProvider);
    await PinPadDialog.showVerify(
      context,
      ref,
      title: s.t('Owner Login (PIN)', 'අයිතිකරු (Owner PIN)'),
      subtitle: s.t(
        'Enter your 4-digit Owner PIN for full access',
        'සම්පූර්ණ ප්‍රවේශය සඳහා 4-digit Owner PIN එක ඇතුළත් කරන්න',
      ),
    );
  }

  Future<void> _signInAsCashier(
    BuildContext context,
    WidgetRef ref,
    StaffCashier cashier,
  ) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => CashierPinVerifyDialog(cashier: cashier),
    );
    if (ok == true) {
      ref.read(ownerPinProvider.notifier).enterCashierSession();
    }
  }

  void _continueAsGenericCashier(WidgetRef ref) {
    ref.read(ownerPinProvider.notifier).enterCashierSession();
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(appStringsProvider);
    final language = ref.watch(appLanguageProvider);
    final shop = ref.watch(shopSettingsProvider);
    final activeCashiers = ref.watch(staffCashiersProvider).activeCashiers;
    final logoBytes = shop.logoBytes;

    return Scaffold(
      backgroundColor: AppTheme.surfaceBg,
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 20, 20, 28),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 460),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Language toggle top-right
                  Align(
                    alignment: Alignment.centerRight,
                    child: OutlinedButton.icon(
                      onPressed: () {
                        ref.read(appLanguageProvider.notifier).setLanguage(
                              language == AppLanguage.en
                                  ? AppLanguage.si
                                  : AppLanguage.en,
                            );
                      },
                      style: OutlinedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 6,
                        ),
                        minimumSize: Size.zero,
                      ),
                      icon: const Icon(Icons.translate_rounded, size: 16),
                      label: Text(
                        language == AppLanguage.en ? 'සිංහල' : 'English',
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),

                  // Shop Branding Header
                  Center(
                    child: Container(
                      width: 72,
                      height: 72,
                      clipBehavior: Clip.antiAlias,
                      decoration: BoxDecoration(
                        color: AppTheme.primaryLight,
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(
                          color: AppTheme.primaryGreen.withValues(alpha: 0.25),
                        ),
                      ),
                      child: logoBytes != null
                          ? Image.memory(logoBytes, fit: BoxFit.contain)
                          : const Icon(
                              Icons.storefront_rounded,
                              size: 38,
                              color: AppTheme.primaryGreen,
                            ),
                    ),
                  ),
                  const SizedBox(height: 14),
                  Text(
                    shop.shopName.trim().isEmpty
                        ? 'My Grocery Shop'
                        : shop.shopName,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.w900,
                      color: AppTheme.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    s.t('Who is using the POS?', 'POS භාවිතා කරන්නේ කවුද?'),
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontSize: 15.5,
                      fontWeight: FontWeight.w700,
                      color: AppTheme.primaryDark,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    s.t(
                      'Select Owner or your Cashier profile and enter your 4-digit PIN',
                      'අයිතිකරු හෝ ඔබේ Cashier නම තෝරා 4-digit PIN එක ඇතුළත් කරන්න',
                    ),
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontSize: 12.5,
                      color: AppTheme.textSecondary,
                    ),
                  ),
                  const SizedBox(height: 24),

                  // Owner Access Card
                  Text(
                    s.t('OWNER', 'අයිතිකරු (OWNER)'),
                    style: const TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 0.7,
                      color: AppTheme.textSecondary,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Card(
                    clipBehavior: Clip.antiAlias,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(18),
                      side: BorderSide(
                        color: AppTheme.primaryGreen.withValues(alpha: 0.45),
                        width: 1.4,
                      ),
                    ),
                    child: InkWell(
                      onTap: () => _signInAsOwner(context, ref),
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Row(
                          children: [
                            Container(
                              width: 52,
                              height: 52,
                              decoration: BoxDecoration(
                                color: AppTheme.primaryLight,
                                borderRadius: BorderRadius.circular(15),
                              ),
                              child: const Icon(
                                Icons.verified_user_rounded,
                                size: 28,
                                color: AppTheme.primaryGreen,
                              ),
                            ),
                            const SizedBox(width: 14),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    s.t('Owner Login', 'අයිතිකරු (Owner)'),
                                    style: const TextStyle(
                                      fontSize: 16,
                                      fontWeight: FontWeight.w800,
                                      color: AppTheme.textPrimary,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    s.t(
                                      'Full access: Profit, Cost, Reports, Staff & Settings',
                                      'සම්පූර්ණ අවසරය: ලාභය, ගත්ත මිල, වාර්තා, සේවකයින් සහ Settings',
                                    ),
                                    style: const TextStyle(
                                      fontSize: 12,
                                      color: AppTheme.textSecondary,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 8),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 6,
                              ),
                              decoration: BoxDecoration(
                                color: AppTheme.primaryGreen,
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const Icon(
                                    Icons.pin_outlined,
                                    size: 14,
                                    color: Colors.white,
                                  ),
                                  const SizedBox(width: 4),
                                  Text(
                                    s.t('PIN', 'PIN'),
                                    style: const TextStyle(
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w800,
                                      color: Colors.white,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),

                  const SizedBox(height: 22),

                  // Cashiers Section
                  Text(
                    s.t('CASHIERS (COUNTER)', 'සේවකයින් (CASHIERS)'),
                    style: const TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 0.7,
                      color: AppTheme.textSecondary,
                    ),
                  ),
                  const SizedBox(height: 8),

                  if (activeCashiers.isEmpty)
                    Card(
                      clipBehavior: Clip.antiAlias,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(18),
                        side: BorderSide(
                          color: AppTheme.warningFg.withValues(alpha: 0.35),
                        ),
                      ),
                      child: InkWell(
                        onTap: () => _continueAsGenericCashier(ref),
                        child: Padding(
                          padding: const EdgeInsets.all(16),
                          child: Row(
                            children: [
                              Container(
                                width: 52,
                                height: 52,
                                decoration: BoxDecoration(
                                  color: AppTheme.warningBg,
                                  borderRadius: BorderRadius.circular(15),
                                ),
                                child: const Icon(
                                  Icons.badge_outlined,
                                  size: 28,
                                  color: AppTheme.warningFg,
                                ),
                              ),
                              const SizedBox(width: 14),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      s.t(
                                        'Continue as Cashier',
                                        'Cashier ලෙස ඉදිරියට යන්න',
                                      ),
                                      style: const TextStyle(
                                        fontSize: 15.5,
                                        fontWeight: FontWeight.w800,
                                        color: AppTheme.textPrimary,
                                      ),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      s.t(
                                        'Billing, Credit Book & Price lookup (Profit & Settings hidden)',
                                        'බිල් දැමීම, ණය පොත සහ මිල බැලීම (ලාභය සහ Settings සඟවා ඇත)',
                                      ),
                                      style: const TextStyle(
                                        fontSize: 12,
                                        color: AppTheme.textSecondary,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const Icon(
                                Icons.arrow_forward_ios_rounded,
                                size: 16,
                                color: AppTheme.warningFg,
                              ),
                            ],
                          ),
                        ),
                      ),
                    )
                  else
                    ...activeCashiers.map((cashier) {
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: Card(
                          clipBehavior: Clip.antiAlias,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(16),
                            side: BorderSide(
                              color: AppTheme.warningFg.withValues(alpha: 0.3),
                            ),
                          ),
                          child: InkWell(
                            onTap: () =>
                                _signInAsCashier(context, ref, cashier),
                            child: Padding(
                              padding: const EdgeInsets.all(14),
                              child: Row(
                                children: [
                                  CircleAvatar(
                                    radius: 24,
                                    backgroundColor: AppTheme.warningBg,
                                    child: Text(
                                      _initials(cashier.name),
                                      style: const TextStyle(
                                        fontSize: 15,
                                        fontWeight: FontWeight.w800,
                                        color: AppTheme.warningFg,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 14),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          cashier.name,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: const TextStyle(
                                            fontSize: 15.5,
                                            fontWeight: FontWeight.w800,
                                            color: AppTheme.textPrimary,
                                          ),
                                        ),
                                        const SizedBox(height: 2),
                                        Text(
                                          s.t(
                                            'Cashier • Tap & enter 4-digit PIN',
                                            'Cashier • 4-digit PIN එක ගහලා log වෙන්න',
                                          ),
                                          style: const TextStyle(
                                            fontSize: 12,
                                            color: AppTheme.textSecondary,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 10,
                                      vertical: 6,
                                    ),
                                    decoration: BoxDecoration(
                                      color: AppTheme.warningBg,
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        const Icon(
                                          Icons.pin_outlined,
                                          size: 14,
                                          color: AppTheme.warningFg,
                                        ),
                                        const SizedBox(width: 4),
                                        Text(
                                          s.t('PIN', 'PIN'),
                                          style: const TextStyle(
                                            fontSize: 11.5,
                                            fontWeight: FontWeight.w800,
                                            color: AppTheme.warningFg,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      );
                    }),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
