import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Controls whether the app follows the phone or uses a fixed appearance.
class ThemeController {
  ThemeController._();

  /// System automatically follows the phone's current light/dark setting.
  static final ValueNotifier<ThemeMode> mode =
      ValueNotifier<ThemeMode>(ThemeMode.system);

  static const String _key = 'theme_mode';

  static Future<void> load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final savedMode = prefs.getString(_key);

      switch (savedMode) {
        case 'light':
          mode.value = ThemeMode.light;
          break;
        case 'dark':
          mode.value = ThemeMode.dark;
          break;
        case 'system':
        default:
          mode.value = ThemeMode.system;
          break;
      }
    } catch (_) {
      // Keep System: Flutter follows the phone's brightness automatically.
      mode.value = ThemeMode.system;
    }
  }

  static Future<void> set(ThemeMode value) async {
    mode.value = value;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_key, value.name);
    } catch (_) {
      // The current session still uses the selected appearance.
    }
  }
}
