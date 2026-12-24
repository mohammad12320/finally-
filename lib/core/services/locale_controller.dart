import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Keeps the user's language choice (Arabic / English) and remembers it.
class LocaleController {
  LocaleController._();

  static final ValueNotifier<Locale> locale = ValueNotifier(const Locale('ar'));
  static const _key = 'language_code';

  static bool get isArabic => locale.value.languageCode == 'ar';

  static Future<void> load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      if (prefs.getString(_key) == 'en') locale.value = const Locale('en');
    } catch (_) {
      // Keep Arabic if storage is unavailable.
    }
    await _syncLauncherName();
  }

  static Future<void> set(Locale value) async {
    locale.value = value;
    await _syncLauncherName();
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_key, value.languageCode);
    } catch (_) {}
  }

  /// Tells Android which app name to show under the icon.
  static Future<void> _syncLauncherName() async {
    try {
      await const MethodChannel('anjezli/launcher')
          .invokeMethod<void>('setLanguage', locale.value.languageCode);
    } catch (_) {
      // Not available in tests or on other platforms.
    }
  }
}

/// Returns the text that matches the selected language.
String tr(String ar, String en) => LocaleController.isArabic ? ar : en;
