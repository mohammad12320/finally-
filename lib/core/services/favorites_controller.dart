import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Providers the customer saved as favorites (stored on this device).
class FavoritesController {
  FavoritesController._();

  static final ValueNotifier<Set<String>> ids = ValueNotifier(<String>{});
  static const _key = 'favorite_providers';
  static bool _loaded = false;

  static Future<void> load() async {
    if (_loaded) return;
    _loaded = true;
    try {
      final prefs = await SharedPreferences.getInstance();
      ids.value = (prefs.getStringList(_key) ?? const <String>[]).toSet();
    } catch (_) {
      // Keep an empty list if storage is unavailable.
    }
  }

  static bool isFavorite(String id) => ids.value.contains(id);

  static Future<void> toggle(String id) async {
    final next = <String>{...ids.value};
    if (!next.remove(id)) next.add(id);
    ids.value = next;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setStringList(_key, next.toList());
    } catch (_) {}
  }
}
