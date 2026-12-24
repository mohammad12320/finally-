import 'package:cloud_firestore/cloud_firestore.dart';
import '../../core/services/locale_controller.dart';
import 'package:flutter/material.dart';

/// Shows how many verified service providers are on the platform.
/// Hidden while loading, on error, or when the count is zero.
class ProviderCountBanner extends StatefulWidget {
  const ProviderCountBanner({super.key});

  @override
  State<ProviderCountBanner> createState() => _ProviderCountBannerState();
}

class _ProviderCountBannerState extends State<ProviderCountBanner> {
  late final Future<int?> _future = _load();

  Future<int?> _load() async {
    try {
      final snap = await FirebaseFirestore.instance
          .collection('providers')
          .where('verified', isEqualTo: true)
          .count()
          .get();
      return snap.count;
    } catch (_) {
      return null;
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    Localizations.localeOf(context); // rebuild when the language changes
    return FutureBuilder<int?>(
      future: _future,
      builder: (context, snap) {
        final n = snap.data;
        if (n == null || n == 0) return const SizedBox.shrink();
        return Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            decoration: BoxDecoration(
              color: cs.primary.withValues(alpha: .08),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: cs.primary.withValues(alpha: .25)),
            ),
            child: Row(
              children: [
                Icon(Icons.verified_user, color: cs.primary),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    tr('$n مقدّم خدمة موثّق على أنجز لي', '$n verified providers on Anjezli'),
                    style: const TextStyle(fontWeight: FontWeight.w800),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
