import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/legacy.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'app_strings.dart';

enum AppLanguage {
  en('en', 'English', 'EN'),
  si('si', 'සිංහල', 'සිං');

  final String code;
  final String displayName;
  final String shortLabel;

  const AppLanguage(this.code, this.displayName, this.shortLabel);

  static AppLanguage fromCode(String? code) {
    return code == 'si' ? AppLanguage.si : AppLanguage.en;
  }
}

class AppLanguageNotifier extends StateNotifier<AppLanguage> {
  static const kAppLanguage = 'app_language';
  bool _hasUserModified = false;

  AppLanguageNotifier() : super(AppLanguage.en) {
    load();
  }

  Future<void> load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      if (_hasUserModified) return;
      final saved = prefs.getString(kAppLanguage);
      state = AppLanguage.fromCode(saved);
    } catch (_) {
      // Keep default English if SharedPreferences is unavailable
    }
  }

  Future<void> setLanguage(AppLanguage language) async {
    _hasUserModified = true;
    state = language;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(kAppLanguage, language.code);
    } catch (_) {}
  }

  Future<void> toggle() {
    return setLanguage(
      state == AppLanguage.en ? AppLanguage.si : AppLanguage.en,
    );
  }
}

final appLanguageProvider =
    StateNotifierProvider<AppLanguageNotifier, AppLanguage>((ref) {
  return AppLanguageNotifier();
});

final appStringsProvider = Provider<AppStrings>((ref) {
  return AppStrings(ref.watch(appLanguageProvider));
});
