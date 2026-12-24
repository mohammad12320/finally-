import 'dart:ui' show PlatformDispatcher;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Controls the app language and remembers the user's explicit choice.
class LocaleController {
  LocaleController._();

  static final ValueNotifier<Locale> locale = ValueNotifier(const Locale('en'));

  static const String _languageKey = 'language_code';
  static const String _initialSelectionKey = 'initial_language_selected';

  static bool _hasCompletedInitialSelection = false;

  static bool get isArabic => locale.value.languageCode == 'ar';
  static bool get hasCompletedInitialSelection => _hasCompletedInitialSelection;
  static bool get needsInitialSelection => !_hasCompletedInitialSelection;

  /// Loads the saved language. On first launch, detects the phone language
  /// for the initial suggestion without treating it as the user's choice.
  static Future<void> load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final savedCode = prefs.getString(_languageKey);
      _hasCompletedInitialSelection = savedCode == 'ar' || savedCode == 'en';

      if (savedCode == 'ar' || savedCode == 'en') {
        locale.value = Locale(savedCode!);
      } else {
        locale.value = _detectSupportedPhoneLocale();
      }
    } catch (_) {
      // If storage is unavailable, still use the phone's supported language.
      locale.value = _detectSupportedPhoneLocale();
      _hasCompletedInitialSelection = false;
    }

    await _syncLauncherName();
  }

  /// Saves a deliberate language selection and completes first-run selection.
  static Future<void> set(Locale value) async {
    final code = value.languageCode == 'ar' ? 'ar' : 'en';
    _hasCompletedInitialSelection = true;
    locale.value = Locale(code);
    await _syncLauncherName();

    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_languageKey, code);
      await prefs.setBool(_initialSelectionKey, true);
    } catch (_) {
      // The current session still uses the selected language.
    }
  }

  static Locale _detectSupportedPhoneLocale() {
    for (final deviceLocale in PlatformDispatcher.instance.locales) {
      if (deviceLocale.languageCode == 'ar') return const Locale('ar');
      if (deviceLocale.languageCode == 'en') return const Locale('en');
    }
    // English is the fallback for unsupported phone languages.
    return const Locale('en');
  }

  /// Tells Android which app name to show under the launcher icon.
  static Future<void> _syncLauncherName() async {
    try {
      await const MethodChannel('anjezli/launcher')
          .invokeMethod<void>('setLanguage', locale.value.languageCode);
    } catch (_) {
      // The channel may not exist on other platforms or in tests.
    }
  }
}

/// Returns text matching the currently selected language.
String tr(String ar, String en) => LocaleController.isArabic ? ar : en;
