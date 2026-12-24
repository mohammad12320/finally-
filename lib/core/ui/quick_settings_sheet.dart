import 'package:flutter/material.dart';

import '../services/locale_controller.dart';
import '../services/theme_controller.dart';

/// Bottom sheet for changing the language and the theme.
Future<void> showQuickSettings(BuildContext context) {
  return showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    builder: (_) => ListenableBuilder(
      listenable: Listenable.merge([LocaleController.locale, ThemeController.mode]),
      builder: (context, _) {
        final titles = Theme.of(context).textTheme.titleMedium;
        Widget chip(String label, bool selected, VoidCallback onTap) => ChoiceChip(
              label: Text(label),
              selected: selected,
              onSelected: (_) => onTap(),
            );
        Widget theme(String label, ThemeMode value) =>
            chip(label, ThemeController.mode.value == value, () => ThemeController.set(value));
        return Directionality(
          textDirection: LocaleController.isArabic ? TextDirection.rtl : TextDirection.ltr,
          child: SafeArea(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
              child: SizedBox(
                width: double.infinity,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(tr('اللغة', 'Language'), style: titles),
                    const SizedBox(height: 8),
                    Wrap(spacing: 8, children: [
                      chip('العربية', LocaleController.isArabic,
                          () => LocaleController.set(const Locale('ar'))),
                      chip('English', !LocaleController.isArabic,
                          () => LocaleController.set(const Locale('en'))),
                    ]),
                    const SizedBox(height: 18),
                    Text(tr('المظهر', 'Theme'), style: titles),
                    const SizedBox(height: 8),
                    Wrap(spacing: 8, runSpacing: 8, children: [
                      theme(tr('نهاري', 'Light'), ThemeMode.light),
                      theme(tr('ليلي', 'Dark'), ThemeMode.dark),
                      theme(tr('حسب الجهاز', 'System'), ThemeMode.system),
                    ]),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    ),
  );
}
