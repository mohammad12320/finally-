import 'package:flutter/material.dart';

import '../../core/services/favorites_controller.dart';
import '../../core/ui/app_colors.dart';
import '../../core/ui/glyph.dart';
import '../../core/ui/motion.dart';
import '../../core/ui/widgets.dart';
import '../../data/models/service_catalog.dart';
import '../../data/repositories/provider_repository.dart';

/// Full profile of a service provider, with a prominent "request" button.
class ProviderProfileScreen extends StatelessWidget {
  const ProviderProfileScreen({
    super.key,
    required this.provider,
    required this.onRequest,
  });

  final ProviderItem provider;
  final VoidCallback onRequest;

  @override
  Widget build(BuildContext context) {
    final p = provider;
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final cat = ServiceCatalog.all.firstWhere(
      (c) => c.id == p.service,
      orElse: () => ServiceCatalog.all.first,
    );
    final colors = AppColors.serviceColors(p.service);
    const green = Color(0xFF3AA37F);

    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('ملف مقدّم الخدمة'),
          actions: [
            ValueListenableBuilder<Set<String>>(
              valueListenable: FavoritesController.ids,
              builder: (context, favs, _) {
                final fav = favs.contains(p.id);
                return IconButton(
                  tooltip: fav ? 'إزالة من المفضلة' : 'إضافة إلى المفضلة',
                  icon: Icon(
                    fav ? Icons.favorite : Icons.favorite_border,
                    color: fav ? Colors.redAccent : null,
                  ),
                  onPressed: () => FavoritesController.toggle(p.id),
                );
              },
            ),
          ],
        ),
        body: ListView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
          children: [
            Center(
              child: GradientBadge(
                gradient: AppColors.serviceGradient(p.service),
                size: 92,
                radius: 30,
                child: AppGlyph('svc:${cat.id}', size: 44, color: Colors.white),
              ),
            ),
            const SizedBox(height: 14),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Flexible(
                  child: Text(
                    p.name,
                    textAlign: TextAlign.center,
                    style: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w900),
                  ),
                ),
                if (p.verified) ...[
                  const SizedBox(width: 6),
                  const Icon(Icons.verified_rounded, color: AppColors.sky),
                ],
              ],
            ),
            const SizedBox(height: 4),
            Text(
              cat.title,
              textAlign: TextAlign.center,
              style: TextStyle(color: colors.first, fontWeight: FontWeight.w800),
            ),
            if (p.city.isNotEmpty) ...[
              const SizedBox(height: 4),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.location_on_outlined, size: 16, color: theme.hintColor),
                  const SizedBox(width: 2),
                  Text(p.city, style: TextStyle(color: theme.hintColor)),
                ],
              ),
            ],
            const SizedBox(height: 14),
            Center(
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
                decoration: BoxDecoration(
                  color: (p.available ? green : Colors.grey).withValues(alpha: .14),
                  borderRadius: BorderRadius.circular(30),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (p.available) ...[
                      const PulseDot(color: green, size: 6),
                      const SizedBox(width: 4),
                    ],
                    Text(
                      p.available ? 'متوفر الآن' : 'غير متاح حالياً',
                      style: TextStyle(
                        color: p.available ? green : Colors.grey,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 20),
            Row(
              children: [
                Expanded(
                  child: _StatBox(
                    icon: Icons.star_rounded,
                    iconColor: AppColors.sun,
                    value: p.ratingCount == 0 ? 'جديد' : p.rating.toStringAsFixed(1),
                    label: 'التقييم',
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _StatBox(
                    icon: Icons.reviews_outlined,
                    iconColor: cs.primary,
                    value: '${p.ratingCount}',
                    label: 'مراجعة',
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _StatBox(
                    icon: Icons.near_me_rounded,
                    iconColor: colors.first,
                    value: p.distanceKm == null ? '—' : '${p.distanceKm!.toStringAsFixed(1)} كم',
                    label: 'المسافة',
                  ),
                ),
              ],
            ),
            _title(context, 'نبذة مهنية'),
            Text(
              p.bio.trim().isEmpty ? 'لم يضف مقدّم الخدمة نبذة بعد.' : p.bio,
              style: const TextStyle(height: 1.6),
            ),
            _title(context, 'الثقة والتوثيق'),
            _InfoRow(
              icon: p.verified ? Icons.verified_user_outlined : Icons.hourglass_bottom,
              color: p.verified ? green : Colors.grey,
              text: p.verified
                  ? 'حساب موثّق: راجع فريق أنجز لي هوية المقدّم ومستنداته.'
                  : 'الحساب قيد التوثيق.',
            ),
            const SizedBox(height: 8),
            const _InfoRow(
              icon: Icons.chat_bubble_outline,
              color: AppColors.sky,
              text: 'يمكنك التواصل مع المقدّم داخل التطبيق بعد قبول طلبك.',
            ),
          ],
        ),
        bottomNavigationBar: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: GradientButton(
              label: 'اطلب من ${p.name}',
              icon: Icons.bolt_rounded,
              onPressed: onRequest,
            ),
          ),
        ),
      ),
    );
  }

  Widget _title(BuildContext context, String text) => Padding(
        padding: const EdgeInsets.only(top: 24, bottom: 8),
        child: Text(
          text,
          style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800),
        ),
      );
}

class _StatBox extends StatelessWidget {
  const _StatBox({
    required this.icon,
    required this.iconColor,
    required this.value,
    required this.label,
  });

  final IconData icon;
  final Color iconColor;
  final String value;
  final String label;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 14),
      decoration: BoxDecoration(
        color: cs.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: cs.outlineVariant.withValues(alpha: .5)),
      ),
      child: Column(
        children: [
          Icon(icon, color: iconColor),
          const SizedBox(height: 6),
          Text(value, style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 16)),
          Text(label, style: TextStyle(fontSize: 12, color: Theme.of(context).hintColor)),
        ],
      ),
    );
  }
}

class _InfoRow extends StatelessWidget {
  const _InfoRow({required this.icon, required this.color, required this.text});

  final IconData icon;
  final Color color;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 20, color: color),
        const SizedBox(width: 10),
        Expanded(child: Text(text, style: const TextStyle(height: 1.5))),
      ],
    );
  }
}
