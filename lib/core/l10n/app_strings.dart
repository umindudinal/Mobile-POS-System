import 'app_language_provider.dart';

/// Lightweight bilingual (English / Sinhala) strings helper.
/// Default language is English (`AppLanguage.en`), switchable live to Sinhala (`AppLanguage.si`).
class AppStrings {
  final AppLanguage language;

  const AppStrings(this.language);

  bool get isSi => language == AppLanguage.si;

  /// Picks [si] when Sinhala is active, otherwise [en].
  String t(String en, String si) => isSi ? si : en;

  // Navigation
  String get navBilling => t('Billing', 'බිල්පත්');
  String get navProducts => t('Products', 'භාණ්ඩ');
  String get navCreditBook => t('Credit Book', 'ණය පොත');
  String get navReports => t('Reports', 'වාර්තා');

  // Common actions & states
  String get cancel => t('Cancel', 'අවලංගු කරන්න');
  String get save => t('Save', 'සුරකින්න');
  String get delete => t('Delete', 'මකන්න');
  String get add => t('Add', 'එකතු කරන්න');
  String get update => t('Update', 'යාවත්කාලීන කරන්න');
  String get ok => t('OK', 'හරි');
  String get all => t('All', 'සියල්ල');
  String get online => t('Online', 'Online');
  String get offline => t('Offline', 'Offline');
  String get signOut => t('Sign Out', 'ඉවත් වන්න');

  // Offline banner
  String get offlineBanner => t(
        'Offline Mode — Bills are saved locally. Sync when back online.',
        'Offline Mode — බිල් phone එකේ save වෙනවා. Internet ආවම Sync කරන්න.',
      );

  // Settings Hub & sub-screens
  String get settingsTitle => t('Settings', 'සැකසුම්');
  String get shopProfileTitle => t('Shop Profile', 'කඩේ විස්තර');
  String get generalPrinterTitle => t('General & Printer', 'සාමාන්‍ය & Printer');
  String get securityPrivacyTitle => t('Security & Privacy', 'ආරක්ෂාව & පෞද්ගලිකත්වය');
  String get cloudBackupTitle => t('Cloud Backup & Data', 'Cloud Backup & දත්ත');
  String get languageTitle => t('App Language', 'App භාෂාව');
  String get languageSubtitle => t(
        'Switch the entire POS interface between English and Sinhala',
        'මුළු POS ඇප් එකේම භාෂාව English හෝ සිංහල වලට මාරු කරන්න',
      );
}
