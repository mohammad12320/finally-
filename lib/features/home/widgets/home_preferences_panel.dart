import 'package:flutter/material.dart';

import '../../../core/services/locale_controller.dart';
import '../../../core/services/theme_controller.dart';

/// Two independent, always-visible preference cards for the home screen.
///
/// Language and appearance are deliberately kept separate so users can find
/// and change either setting without opening a menu or leaving the home page.
class HomePreferencesPanel extends StatelessWidget {
  const HomePreferencesPanel({super.key});

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([
        LocaleController.locale,
        ThemeController.mode,
      ]),
      builder: (context, _) {
        final theme = Theme.of(context);
        final colors = theme.colorScheme;
        final selectedLanguage = LocaleController.locale.value.languageCode;
        final selectedTheme = ThemeController.mode.value;

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _PreferenceCard(
              icon: Icons.translate_rounded,
              title: tr('اللغة', 'Language'),
              subtitle: tr(
                'اختر لغة التطبيق',
                'Choose your app language',
              ),
              child: Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  _PreferenceChoice(
                    label: 'العربية',
                    selected: selectedLanguage == 'ar',
                    onSelected: () => LocaleController.set(const Locale('ar')),
                  ),
                  _PreferenceChoice(
                    label: 'English',
                    selected: selectedLanguage == 'en',
                    onSelected: () => LocaleController.set(const Locale('en')),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 10),
            _PreferenceCard(
              icon: Icons.contrast_rounded,
              title: tr('المظهر', 'Appearance'),
              subtitle: tr(
                'اختر شكل التطبيق',
                'Choose how the app looks',
              ),
              child: Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  _PreferenceChoice(
                    icon: Icons.light_mode_outlined,
                    label: tr('نهاري', 'Light'),
                    selected: selectedTheme == ThemeMode.light,
                    onSelected: () => ThemeController.set(ThemeMode.light),
                  ),
                  _PreferenceChoice(
                    icon: Icons.dark_mode_outlined,
                    label: tr('ليلي', 'Dark'),
                    selected: selectedTheme == ThemeMode.dark,
                    onSelected: () => ThemeController.set(ThemeMode.dark),
                  ),
                  _PreferenceChoice(
                    icon: Icons.settings_suggest_outlined,
                    label: tr('حسب الجهاز', 'System'),
                    selected: selectedTheme == ThemeMode.system,
                    onSelected: () => ThemeController.set(ThemeMode.system),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 2),
            Text(
              tr(
                'يتم حفظ اختياراتك تلقائياً.',
                'Your preferences are saved automatically.',
              ),
              style: theme.textTheme.bodySmall?.copyWith(
                color: colors.onSurfaceVariant,
              ),
            ),
          ],
        );
      },
    );
  }
}

class _PreferenceCard extends StatelessWidget {
  const _PreferenceCard({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.child,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 38,
                  height: 38,
                  decoration: BoxDecoration(
                    color: colors.secondaryContainer,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(icon, color: colors.onSecondaryContainer),
                ),
                const SizedBox(width: 11),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        subtitle,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: colors.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 13),
            child,
          ],
        ),
      ),
    );
  }
}

class _PreferenceChoice extends StatelessWidget {
  const _PreferenceChoice({
    required this.label,
    required this.selected,
    required this.onSelected,
    this.icon,
  });

  final String label;
  final bool selected;
  final VoidCallback onSelected;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;

    return ChoiceChip(
      avatar: icon == null
          ? null
          : Icon(
              icon,
              size: 18,
              color: selected ? colors.onSecondaryContainer : colors.onSurfaceVariant,
            ),
      label: Text(label),
      selected: selected,
      showCheckmark: true,
      onSelected: (_) => onSelected(),
      selectedColor: colors.secondaryContainer,
      side: BorderSide(
        color: selected ? colors.primary : colors.outlineVariant,
        width: selected ? 1.2 : 0.8,
      ),
      labelStyle: TextStyle(
        color: selected ? colors.onSecondaryContainer : colors.onSurface,
        fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
      ),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(13),
      ),
    );
  }
}
