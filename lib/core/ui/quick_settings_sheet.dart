import 'package:flutter/material.dart';

import '../services/locale_controller.dart';
import '../services/theme_controller.dart';

/// Language picker.
Future<void> showLanguageSheet(BuildContext context) => _picker<String>(
      context,
      title: tr('اللغة', 'Language'),
      current: LocaleController.locale.value.languageCode,
      options: const [
        ('ar', 'العربية', Icons.language),
        ('en', 'English', Icons.language),
      ],
      onPick: (code) => LocaleController.set(Locale(code)),
    );

/// Theme picker.
Future<void> showThemeSheet(BuildContext context) => _picker<ThemeMode>(
      context,
      title: tr('المظهر', 'Theme'),
      current: ThemeController.mode.value,
      options: [
        (ThemeMode.light, tr('نهاري', 'Light'), Icons.light_mode_outlined),
        (ThemeMode.dark, tr('ليلي', 'Dark'), Icons.dark_mode_outlined),
        (ThemeMode.system, tr('حسب إعدادات الجهاز', 'Use device setting'), Icons.phone_android),
      ],
      onPick: ThemeController.set,
    );

Future<void> _picker<T>(
  BuildContext context, {
  required String title,
  required T current,
  required List<(T, String, IconData)> options,
  required void Function(T) onPick,
}) {
  return showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    builder: (sheet) => SafeArea(
      child: SingleChildScrollView(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Text(title, style: Theme.of(sheet).textTheme.titleMedium),
          const SizedBox(height: 8),
          for (final (value, label, icon) in options)
            ListTile(
              leading: Icon(icon),
              title: Text(label),
              selected: value == current,
              trailing: value == current ? const Icon(Icons.check) : null,
              onTap: () {
                Navigator.pop(sheet);
                onPick(value);
              },
            ),
          const SizedBox(height: 8),
        ]),
      ),
    ),
  );
}
