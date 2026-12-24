import 'package:flutter/material.dart';
import '../../core/services/favorites_controller.dart';
import '../../core/ui/glyph.dart';
import '../../core/ui/app_colors.dart';
import '../../core/ui/motion.dart';
import '../../core/ui/widgets.dart';
import '../../core/utils/friendly_error.dart';
import '../../data/models/service_catalog.dart';
import '../../data/repositories/provider_repository.dart';
import '../maps/providers_map_screen.dart';
import 'provider_profile_screen.dart';

class ProvidersTab extends StatefulWidget {
  final String serviceId;
  final String serviceTitle;
  final double? userLat;
  final double? userLon;
  final void Function(ProviderItem provider) onSelectProvider;

  const ProvidersTab({
    super.key,
    required this.serviceId,
    required this.serviceTitle,
    this.userLat,
    this.userLon,
    required this.onSelectProvider,
  });

  @override
  State<ProvidersTab> createState() => _ProvidersTabState();
}

class _ProvidersTabState extends State<ProvidersTab> {
  final ProviderRepository _repo = ProviderRepository();
  List<ProviderItem> _providers = [];
  bool _loading = true;
  String? _error;
  bool _onlyAvailable = false;
  late bool _sortByRating = !_hasLocation;
  double _radiusKm = 25.0;
  ProviderItem? _selected;
  String _search = '';
  bool _onlyFavorites = false;

  bool get _hasLocation => widget.userLat != null && widget.userLon != null;

  @override
  void initState() {
    super.initState();
    FavoritesController.load();
    _load();
  }

  List<ProviderItem> get _visible {
    final favs = FavoritesController.ids.value;
    return _providers.where((p) {
      if (_onlyFavorites && !favs.contains(p.id)) return false;
      if (_search.isEmpty) return true;
      return p.name.toLowerCase().contains(_search) ||
          p.city.toLowerCase().contains(_search) ||
          p.bio.toLowerCase().contains(_search);
    }).toList();
  }

  void _openProfile(ProviderItem p) {
    Navigator.of(context).push(
      SmoothPageRoute<void>(
        builder: (_) => ProviderProfileScreen(
          provider: p,
          onRequest: () {
            Navigator.of(context).pop();
            widget.onSelectProvider(p);
          },
        ),
      ),
    );
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final items = await _repo.nearby(
        serviceId: widget.serviceId,
        userLat: widget.userLat,
        userLon: widget.userLon,
        radiusKm: _radiusKm,
        onlyAvailable: _onlyAvailable,
      );
      _applySort(items);
      if (!mounted) return;
      setState(() {
        _providers = items;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = friendlyError(e);
        _loading = false;
      });
    }
  }

  void _applySort(List<ProviderItem> items) {
    if (_sortByRating) {
      items.sort((a, b) {
        final cmp = b.rating.compareTo(a.rating);
        return cmp != 0 ? cmp : (a.distanceKm ?? 0).compareTo(b.distanceKm ?? 0);
      });
    } else {
      items.sort((a, b) => (a.distanceKm ?? 0).compareTo(b.distanceKm ?? 0));
    }
  }

  void _openMap() {
    Navigator.of(context).push(
      SmoothPageRoute<void>(
        flat: true,
        builder: (_) => ProvidersMapScreen(
          providers: _providers,
          userLat: widget.userLat,
          userLon: widget.userLon,
          title: 'مقدمو ${widget.serviceTitle}',
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        appBar: AppBar(
          title: Text('مقدمو ${widget.serviceTitle}'),
          actions: [
            IconButton(
              icon: const Icon(Icons.map_rounded),
              tooltip: 'عرض على الخريطة',
              onPressed: _loading || _providers.isEmpty ? null : _openMap,
            ),
            if (_hasLocation)
              IconButton(
                icon: Icon(_sortByRating ? Icons.star_rounded : Icons.near_me_rounded),
                tooltip: _sortByRating ? 'الأعلى تقييمًا' : 'الأقرب أولاً',
                onPressed: () {
                  Haptic.tap();
                  setState(() {
                    _sortByRating = !_sortByRating;
                    _applySort(_providers);
                  });
                },
              ),
          ],
        ),
        body: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
              child: Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [
                      cs.primary.withValues(alpha: .16),
                      AppColors.violet.withValues(alpha: .10),
                    ],
                  ),
                  borderRadius: BorderRadius.circular(18),
                ),
                child: Row(
                  children: [
                    Icon(Icons.near_me_rounded, color: cs.primary),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        _hasLocation
                            ? '${_providers.length} مقدم ضمن ${_radiusKm.toInt()} كم'
                            : '${_providers.length} مقدم خدمة — الموقع غير محدد، لذا لا تظهر المسافة',
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                    ),
                    FilterChip(
                      label: const Text('متوفر الآن'),
                      selected: _onlyAvailable,
                      onSelected: (val) {
                        Haptic.tap();
                        setState(() => _onlyAvailable = val);
                        _load();
                      },
                    ),
                  ],
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
              child: Row(
                children: [
                  Expanded(
                    child: TextField(
                      onChanged: (v) => setState(() => _search = v.trim().toLowerCase()),
                      decoration: const InputDecoration(
                        hintText: 'ابحث بالاسم أو المدينة',
                        prefixIcon: Icon(Icons.search),
                        isDense: true,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  FilterChip(
                    avatar: const Icon(Icons.favorite, size: 16, color: Colors.redAccent),
                    label: const Text('المفضلة'),
                    selected: _onlyFavorites,
                    onSelected: (v) {
                      Haptic.tap();
                      setState(() => _onlyFavorites = v);
                    },
                  ),
                ],
              ),
            ),
            Expanded(child: _buildBody()),
          ],
        ),
        bottomNavigationBar: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: GradientButton(
              label: _selected == null ? 'اختر مقدّم الخدمة أولاً' : 'اطلب من ${_selected!.name}',
              icon: Icons.bolt_rounded,
              onPressed: _selected == null ? null : () => widget.onSelectProvider(_selected!),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildBody() {
    if (_loading) {
      return const SkeletonList(count: 5, height: 104);
    }
    if (_error != null) {
      return EmptyState(
        emoji: '📡',
        title: _error ?? 'تعذّر تحميل المزوّدين',
        action: OutlinedButton.icon(
          onPressed: _load,
          icon: const Icon(Icons.refresh_rounded),
          label: const Text('إعادة المحاولة'),
        ),
      );
    }
    if (_providers.isEmpty) {
      return EmptyState(
        emoji: '🔍',
        title: _hasLocation
            ? 'لا يوجد مزوّدون ضمن نطاق ${_radiusKm.toInt()} كم'
            : 'لا يوجد مزوّدون لهذه الخدمة حالياً',
        subtitle: 'جرّب توسيع البحث أو العودة لاحقاً.',
        action: (_hasLocation && _radiusKm < 100)
            ? OutlinedButton.icon(
                onPressed: () {
                  setState(() => _radiusKm = _radiusKm == 25.0 ? 50.0 : 100.0);
                  _load();
                },
                icon: const Icon(Icons.radar_rounded),
                label: Text('توسيع البحث إلى ${_radiusKm == 25.0 ? 50 : 100} كم'),
              )
            : null,
      );
    }
    final list = _visible;
    if (list.isEmpty) {
      return EmptyState(
        emoji: '🔍',
        title: _onlyFavorites ? 'لا توجد مفضلة بعد' : 'لا نتائج مطابقة لبحثك',
        subtitle: _onlyFavorites
            ? 'اضغط على القلب في بطاقة المقدّم لحفظه هنا.'
            : 'جرّب كلمات أخرى.',
      );
    }
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView.separated(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
        itemCount: list.length,
        separatorBuilder: (_, __) => const SizedBox(height: 12),
        itemBuilder: (context, index) {
          final p = list[index];
          return FadeSlideIn.staggered(
            key: ValueKey(p.id),
            index: index,
            child: _ProviderTile(
              provider: p,
              selected: _selected?.id == p.id,
              onTap: () => setState(() => _selected = p),
              onProfile: () => _openProfile(p),
            ),
          );
        },
      ),
    );
  }
}

class _ProviderTile extends StatelessWidget {
  const _ProviderTile({
    required this.provider,
    required this.selected,
    required this.onTap,
    required this.onProfile,
  });

  final ProviderItem provider;
  final bool selected;
  final VoidCallback onTap;
  final VoidCallback onProfile;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final p = provider;
    final cat = ServiceCatalog.all.firstWhere(
      (c) => c.id == p.service,
      orElse: () => ServiceCatalog.all.first,
    );
    final colors = AppColors.serviceColors(p.service);
    return Pressable(
      onTap: onTap,
      scale: .98,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 250),
        curve: Curves.easeOut,
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: cs.surface,
          borderRadius: BorderRadius.circular(22),
          border: Border.all(
            color: selected ? colors.first : cs.outlineVariant.withValues(alpha: .5),
            width: selected ? 2 : 1,
          ),
          boxShadow: selected
              ? [
                  BoxShadow(
                    color: colors.first.withValues(alpha: .28),
                    blurRadius: 18,
                    offset: const Offset(0, 8),
                  ),
                ]
              : const [],
        ),
        child: Row(
          children: [
            GradientBadge(
              gradient: AppColors.serviceGradient(p.service),
              size: 54,
              child: AppGlyph('svc:${cat.id}', size: 26),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Flexible(
                        child: Text(
                          p.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16),
                        ),
                      ),
                      if (p.verified) ...[
                        const SizedBox(width: 4),
                        const Icon(Icons.verified_rounded, size: 17, color: AppColors.sky),
                      ],
                    ],
                  ),
                  const SizedBox(height: 3),
                  Text(
                    p.bio.isEmpty ? p.city : '${p.city} • ${p.bio}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(color: Theme.of(context).hintColor, fontSize: 12.5),
                  ),
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      const Icon(Icons.star_rounded, size: 17, color: AppColors.sun),
                      Text(
                        p.ratingCount == 0
                            ? ' جديد'
                            : ' ${p.rating.toStringAsFixed(1)} (${p.ratingCount})',
                        style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 12.5),
                      ),
                      const SizedBox(width: 12),
                      if (p.available) const PulseDot(color: Color(0xFF3AA37F), size: 6),
                      Text(
                        p.available ? 'متوفر الآن' : 'غير متاح',
                        style: TextStyle(
                          color: p.available ? const Color(0xFF3AA37F) : Colors.grey,
                          fontWeight: FontWeight.w700,
                          fontSize: 12.5,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            if (p.distanceKm != null)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                decoration: BoxDecoration(
                  color: colors.first.withValues(alpha: .14),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  '${p.distanceKm!.toStringAsFixed(1)} كم',
                  style: TextStyle(
                    color: colors.first,
                    fontWeight: FontWeight.w800,
                    fontSize: 12,
                  ),
                ),
              ),
            const SizedBox(width: 2),
            Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                ValueListenableBuilder<Set<String>>(
                  valueListenable: FavoritesController.ids,
                  builder: (context, favs, _) {
                    final fav = favs.contains(p.id);
                    return IconButton(
                      visualDensity: VisualDensity.compact,
                      tooltip: fav ? 'إزالة من المفضلة' : 'إضافة إلى المفضلة',
                      icon: Icon(
                        fav ? Icons.favorite : Icons.favorite_border,
                        color: fav ? Colors.redAccent : null,
                      ),
                      onPressed: () => FavoritesController.toggle(p.id),
                    );
                  },
                ),
                IconButton(
                  visualDensity: VisualDensity.compact,
                  tooltip: 'عرض الملف الشخصي',
                  icon: const Icon(Icons.account_circle_outlined),
                  onPressed: onProfile,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
