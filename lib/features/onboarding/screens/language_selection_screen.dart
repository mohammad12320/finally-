import 'package:flutter/material.dart';

import '../../../core/services/locale_controller.dart';

/// Shown once on first launch, before authentication.
class LanguageSelectionScreen extends StatefulWidget {
  const LanguageSelectionScreen({super.key});

  @override
  State<LanguageSelectionScreen> createState() => _LanguageSelectionScreenState();
}

class _LanguageSelectionScreenState extends State<LanguageSelectionScreen> {
  late String _selectedCode;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _selectedCode = LocaleController.locale.value.languageCode;
  }

  Future<void> _continue() async {
    if (_saving) return;
    setState(() => _saving = true);
    await LocaleController.set(Locale(_selectedCode));
    // LocaleController.locale notifies MaterialApp and the startup gate.
  }

  @override
  Widget build(BuildContext context) {
    final isArabic = LocaleController.isArabic;
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 460),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Icon(Icons.translate_rounded, size: 54, color: colors.primary),
                  const SizedBox(height: 24),
                  Text(
                    isArabic ? 'مرحباً بك في أنجز لي' : 'Welcome to Anjezli',
                    textAlign: TextAlign.center,
                    style: theme.textTheme.headlineSmall?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    isArabic
                        ? 'اختر اللغة التي تفضل استخدامها في التطبيق.'
                        : 'Choose the language you want to use in the app.',
                    textAlign: TextAlign.center,
                    style: theme.textTheme.bodyLarge?.copyWith(
                      color: colors.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 28),
                  _LanguageOption(
                    title: 'العربية',
                    subtitle: isArabic ? 'اللغة العربية' : 'Arabic',
                    selected: _selectedCode == 'ar',
                    onTap: () => setState(() => _selectedCode = 'ar'),
                  ),
                  const SizedBox(height: 12),
                  _LanguageOption(
                    title: 'English',
                    subtitle: isArabic ? 'اللغة الإنجليزية' : 'English language',
                    selected: _selectedCode == 'en',
                    onTap: () => setState(() => _selectedCode = 'en'),
                  ),
                  const SizedBox(height: 28),
                  FilledButton(
                    onPressed: _saving ? null : _continue,
                    style: FilledButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 16),
                    ),
                    child: _saving
                        ? const SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : Text(isArabic ? 'متابعة' : 'Continue'),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    isArabic
                        ? 'يمكنك تغيير اللغة لاحقاً من إعدادات التطبيق.'
                        : 'You can change the language later in app settings.',
                    textAlign: TextAlign.center,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: colors.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _LanguageOption extends StatelessWidget {
  const _LanguageOption({
    required this.title,
    required this.subtitle,
    required this.selected,
    required this.onTap,
  });

  final String title;
  final String subtitle;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;

    return Card(
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: const TextStyle(fontWeight: FontWeight.w800)),
                    const SizedBox(height: 3),
                    Text(
                      subtitle,
                      style: TextStyle(color: colors.onSurfaceVariant, fontSize: 13),
                    ),
                  ],
                ),
              ),
              Icon(
                selected ? Icons.radio_button_checked : Icons.radio_button_off,
                color: selected ? colors.primary : colors.onSurfaceVariant,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
