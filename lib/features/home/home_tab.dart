import 'package:cloud_firestore/cloud_firestore.dart';
import '../../core/services/locale_controller.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import '../../core/ui/app_colors.dart';
import '../../core/ui/motion.dart';
import '../../core/ui/tiles.dart';
import '../../core/ui/widgets.dart';
import 'provider_count_banner.dart';
import 'widgets/home_preferences_panel.dart';
import '../maps/map_utils.dart';
import '../maps/providers_map_screen.dart';
import '../../data/repositories/provider_repository.dart';
import '../../data/models/service_catalog.dart';
import '../providers/providers_tab.dart';
import '../providers/provider_profile_screen.dart';
import '../requests/create_request_screen.dart';

class HomeTab extends StatefulWidget {
  const HomeTab({super.key});

  @override
  State<HomeTab> createState() => _HomeTabState();
}

class _HomeTabState extends State<HomeTab> {
  String _query = '';
  double? _lat;
  double? _lon;
  bool _locationLoading = false;
  bool _nearbyLoading = false;
  List<ProviderItem> _nearbyProviders = [];
  String? _nearbyError;
  final ProviderRepository _providerRepository = ProviderRepository();

  @override
  void initState() {
    super.initState();
    _initLocation();
  }

  Future<void> _initLocation() async {
    try {
      final uid = FirebaseAuth.instance.currentUser?.uid;
      if (uid == null) return;
      final doc = await FirebaseFirestore.instance.collection('users').doc(uid).get();
      final point = doc.data()?['location'];
      if (point is GeoPoint && mounted) {
        setState(() { _lat = point.latitude; _lon = point.longitude; });
      }
    } catch (_) {
      // Continue with a fresh location request; location is optional.
    }
    if (!mounted) return;
    // On first entry, request permission once through the OS prompt. If the
    // customer declines, the rest of the app remains fully usable.
    await _ensureLocation(refresh: true, showMessage: false);
    await _loadNearbyProviders();
  }

  Future<bool> _ensureLocation({bool refresh = false, bool showMessage = true}) async {
    if (!refresh && _lat != null && _lon != null) return true;
    if (_locationLoading) return false;
    setState(() => _locationLoading = true);
    try {
      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) permission = await Geolocator.requestPermission();
      if (permission == LocationPermission.denied || permission == LocationPermission.deniedForever || permission == LocationPermission.unableToDetermine) {
        if (mounted && showMessage) ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(tr('لم يُسمح بالوصول إلى الموقع. يمكنك استخدام التطبيق، لكن لن تظهر الخدمات الأقرب.', 'Location access was denied. You can still use the app, but nearby services won\'t show.'))),
        );
        return false;
      }
      if (!await Geolocator.isLocationServiceEnabled()) {
        if (mounted && showMessage) ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(tr('خدمة الموقع (GPS) مغلقة. فعّلها لعرض الخدمات القريبة.', 'GPS is off. Turn it on to see nearby services.'))),
        );
        return false;
      }
      final position = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(accuracy: LocationAccuracy.medium),
      );
      final uid = FirebaseAuth.instance.currentUser?.uid;
      if (uid == null) return false;
      await FirebaseFirestore.instance.collection('users').doc(uid).set({
        'location': GeoPoint(position.latitude, position.longitude),
        'locationUpdatedAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));
      if (!mounted) return false;
      setState(() { _lat = position.latitude; _lon = position.longitude; });
      return true;
    } catch (_) {
      if (mounted && showMessage) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(tr('تعذّر تحديد الموقع. حاول مرة أخرى لاحقاً.', 'Could not get your location. Try again later.'))));
      return false;
    } finally {
      if (mounted) setState(() => _locationLoading = false);
    }
  }

  Future<void> _loadNearbyProviders() async {
    if (_lat == null || _lon == null) {
      if (mounted) setState(() { _nearbyProviders = []; _nearbyLoading = false; });
      return;
    }
    setState(() { _nearbyLoading = true; _nearbyError = null; });
    try {
      final providers = await _providerRepository.nearestAcrossServices(
        userLat: _lat!, userLon: _lon!, radiusKm: 30, limit: 8,
      );
      if (!mounted) return;
      setState(() { _nearbyProviders = providers; _nearbyLoading = false; });
    } catch (_) {
      if (!mounted) return;
      setState(() { _nearbyError = tr('تعذّر تحميل مقدمي الخدمة القريبين', 'Could not load nearby providers'); _nearbyLoading = false; });
    }
  }

  void _requestProvider(ProviderItem provider) {
    Navigator.push(context, SmoothPageRoute<void>(
      builder: (_) => CreateRequestScreen(provider: provider),
    ));
  }

  Future<void> _openProviderOnMaps(ProviderItem provider) async {
    final ok = await MapLinks.directions(provider.location.latitude, provider.location.longitude);
    if (!ok && mounted) {
      showAppSnack(context, tr('تعذّر فتح خرائط Google على هذا الجهاز.', 'Could not open Google Maps on this device.'), error: true);
    }
  }

  void _openNearbyMap() {
    if (_nearbyProviders.isEmpty) return;
    Navigator.push(context, SmoothPageRoute<void>(
      flat: true,
      builder: (_) => ProvidersMapScreen(
        providers: _nearbyProviders,
        userLat: _lat,
        userLon: _lon,
        title: tr('الأقرب إليك', 'Nearest to you'),
      ),
    ));
  }

  List<LiveFace> _liveFaces() {
    final n = _nearbyProviders.length;
    return [
      LiveFace(emoji: '🛠️', title: tr('اطلب فنياً بدقائق', 'Book a pro in minutes'), subtitle: tr('فنيون موثّقون حولك وجاهزون', 'Verified pros ready near you')),
      if (n > 0)
        LiveFace(
          emoji: '📍',
          title: n == 1 ? tr('فني قريب منك الآن', '1 pro near you now') : tr('$n من الفنيين القريبين منك', '$n pros near you'),
          subtitle: tr('اضغط لعرضهم على الخريطة', 'Tap to see them on the map'),
        )
      else
        LiveFace(
          emoji: '📍',
          title: _lat == null ? tr('فعّل موقعك', 'Turn on location') : tr('نبحث لك عن الأقرب', 'Finding the nearest'),
          subtitle: tr('لنعرض لك أقرب الفنيين إليك', 'So we can show pros near you'),
        ),
      LiveFace(emoji: '🗺️', title: tr('تتبّع فنيك مباشرة', 'Track your pro live'), subtitle: tr('على الخريطة لحظة بلحظة', 'On the map, in real time')),
    ];
  }

  Future<void> _liveTileTap() async {
    if (_nearbyProviders.isNotEmpty) {
      _openNearbyMap();
      return;
    }
    final ok = await _ensureLocation(refresh: true);
    if (ok) await _loadNearbyProviders();
  }

  /// Metro-style layout: wide tile, then two squares, repeating.
  List<Widget> _metroRows(List<ServiceCategory> items) {
    final rows = <Widget>[
      LiveTile(faces: _liveFaces(), onTap: _liveTileTap),
      const SizedBox(height: 12),
      const ProviderCountBanner(),
    ];
    var pos = 0;
    var r = 0;
    while (pos < items.length) {
      if (r.isEven) {
        final c = items[pos];
        rows.add(ServiceTile(
          serviceId: c.id,
          title: c.title,
          emoji: c.emoji,
          wide: true,
          index: pos,
          onTap: () => _openCategory(c),
        ));
        pos += 1;
      } else {
        final a = items[pos];
        final hasB = pos + 1 < items.length;
        final b = hasB ? items[pos + 1] : null;
        rows.add(Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: ServiceTile(
                serviceId: a.id,
                title: a.title,
                emoji: a.emoji,
                index: pos,
                onTap: () => _openCategory(a),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: b == null
                  ? const SizedBox.shrink()
                  : ServiceTile(
                      serviceId: b.id,
                      title: b.title,
                      emoji: b.emoji,
                      index: pos + 1,
                      onTap: () => _openCategory(b),
                    ),
            ),
          ],
        ));
        pos += 2;
      }
      r++;
      rows.add(const SizedBox(height: 12));
    }
    return rows;
  }

  Future<void> _openCategory(ServiceCategory category) async {
    // Location is optional: providers are shown even without it (no distance).
    Navigator.push(context, SmoothPageRoute<void>(builder: (_) => ProvidersTab(
      serviceId: category.id,
      serviceTitle: category.title,
      userLat: _lat,
      userLon: _lon,
      onSelectProvider: (provider) => Navigator.push(context,
        SmoothPageRoute<void>(builder: (_) => CreateRequestScreen(provider: provider)),
      ),
    )));
  }


  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final query = _query.trim().toLowerCase();
    final categories = ServiceCatalog.all.where((s) {
      return query.isEmpty ||
          s.titleAr.toLowerCase().contains(query) ||
          s.titleEn.toLowerCase().contains(query);
    }).toList();

    final displayName = FirebaseAuth.instance.currentUser?.displayName?.trim();
    final firstName = (displayName == null || displayName.isEmpty)
        ? null
        : displayName.split(RegExp(r'\s+')).first;

    final featured = [..._nearbyProviders]
      ..sort((a, b) {
        if (a.available != b.available) return a.available ? -1 : 1;
        if (a.verified != b.verified) return a.verified ? -1 : 1;
        return b.rating.compareTo(a.rating);
      });

    Localizations.localeOf(context);

    return Directionality(
      textDirection: LocaleController.isArabic ? TextDirection.rtl : TextDirection.ltr,
      child: Scaffold(
        body: SafeArea(
          child: CustomScrollView(
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            slivers: [
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(18, 10, 18, 0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Brand and current location.
                      Row(
                        children: [
                          Container(
                            width: 46,
                            height: 46,
                            decoration: BoxDecoration(
                              gradient: AppColors.brand,
                              borderRadius: BorderRadius.circular(15),
                            ),
                            child: const Icon(
                              Icons.home_repair_service_rounded,
                              color: Colors.white,
                              size: 25,
                            ),
                          ),
                          const SizedBox(width: 11),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  tr('أنجز لي', 'Anjezli'),
                                  style: theme.textTheme.titleLarge?.copyWith(
                                    fontWeight: FontWeight.w900,
                                    height: 1.1,
                                  ),
                                ),
                                Text(
                                  tr('خدمات تثق بها', 'Services you can trust'),
                                  style: theme.textTheme.labelSmall?.copyWith(
                                    color: cs.onSurfaceVariant,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Material(
                            color: cs.surfaceContainerHighest.withValues(alpha: .65),
                            borderRadius: BorderRadius.circular(14),
                            child: InkWell(
                              borderRadius: BorderRadius.circular(14),
                              onTap: _locationLoading
                                  ? null
                                  : () async {
                                      final ok = await _ensureLocation(refresh: true);
                                      if (ok) await _loadNearbyProviders();
                                    },
                              child: Padding(
                                padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 9),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(
                                      _lat == null ? Icons.location_off_outlined : Icons.location_on_rounded,
                                      size: 17,
                                      color: cs.primary,
                                    ),
                                    const SizedBox(width: 5),
                                    Text(
                                      _locationLoading
                                          ? tr('جارٍ التحديد', 'Locating')
                                          : _lat == null
                                              ? tr('حدد موقعك', 'Set location')
                                              : tr('موقعي', 'My location'),
                                      style: theme.textTheme.labelMedium?.copyWith(
                                        fontWeight: FontWeight.w800,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 25),

                      // Personal greeting and primary value proposition.
                      Text(
                        firstName == null
                            ? tr('أهلاً بك 👋', 'Welcome 👋')
                            : tr('أهلاً، $firstName 👋', 'Hello, $firstName 👋'),
                        style: theme.textTheme.headlineSmall?.copyWith(
                          fontWeight: FontWeight.w900,
                          color: cs.onSurface,
                        ),
                      ),
                      const SizedBox(height: 5),
                      Text(
                        tr('ما الخدمة التي تحتاجها اليوم؟', 'What service do you need today?'),
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: cs.onSurfaceVariant,
                        ),
                      ),
                      const SizedBox(height: 16),

                      // Main search.
                      TextField(
                        onChanged: (value) => setState(() => _query = value),
                        textInputAction: TextInputAction.search,
                        decoration: InputDecoration(
                          hintText: tr(
                            'ابحث عن كهربائي، سبّاك، نجّار...',
                            'Search electrician, plumber, carpenter...',
                          ),
                          prefixIcon: const Icon(Icons.search_rounded),
                          suffixIcon: _query.isEmpty
                              ? null
                              : IconButton(
                                  tooltip: tr('مسح البحث', 'Clear search'),
                                  onPressed: () => setState(() => _query = ''),
                                  icon: const Icon(Icons.close_rounded),
                                ),
                          filled: true,
                          fillColor: cs.surface,
                          contentPadding: const EdgeInsets.symmetric(vertical: 17),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(18),
                            borderSide: BorderSide(color: cs.outlineVariant.withValues(alpha: .55)),
                          ),
                          enabledBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(18),
                            borderSide: BorderSide(color: cs.outlineVariant.withValues(alpha: .55)),
                          ),
                        ),
                      ),
                      const SizedBox(height: 14),
                      const HomePreferencesPanel(),
                      if (query.isEmpty) ...[
                        const SizedBox(height: 18),

                        // Compact location callout.
                        if (_lat == null)
                          Container(
                            width: double.infinity,
                            padding: const EdgeInsets.all(18),
                            decoration: BoxDecoration(
                              gradient: AppColors.brand,
                              borderRadius: BorderRadius.circular(22),
                            ),
                            child: Row(
                              children: [
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        tr('اعثر على الأقرب إليك', 'Find services near you'),
                                        style: const TextStyle(
                                          color: Colors.white,
                                          fontSize: 17,
                                          fontWeight: FontWeight.w900,
                                        ),
                                      ),
                                      const SizedBox(height: 5),
                                      Text(
                                        tr(
                                          'فعّل موقعك لمعرفة المسافة إلى مقدمي الخدمة.',
                                          'Enable location to see distances to nearby providers.',
                                        ),
                                        style: const TextStyle(
                                          color: Colors.white70,
                                          fontSize: 12,
                                          height: 1.4,
                                        ),
                                      ),
                                      const SizedBox(height: 12),
                                      FilledButton.tonalIcon(
                                        onPressed: _locationLoading
                                            ? null
                                            : () async {
                                                final ok = await _ensureLocation(refresh: true);
                                                if (ok) await _loadNearbyProviders();
                                              },
                                        icon: _locationLoading
                                            ? const SizedBox(
                                                width: 15,
                                                height: 15,
                                                child: CircularProgressIndicator(strokeWidth: 2),
                                              )
                                            : const Icon(Icons.my_location_rounded, size: 17),
                                        label: Text(
                                          _locationLoading
                                              ? tr('جارٍ تحديد الموقع', 'Locating')
                                              : tr('تحديد موقعي', 'Use my location'),
                                        ),
                                        style: FilledButton.styleFrom(
                                          backgroundColor: Colors.white,
                                          foregroundColor: AppColors.navy,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Icon(
                                  Icons.location_searching_rounded,
                                  size: 58,
                                  color: Colors.white.withValues(alpha: .22),
                                ),
                              ],
                            ),
                          ),

                        const SizedBox(height: 24),

                        // Nearby / featured providers.
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                tr('مقدمو خدمة بالقرب منك', 'Service providers near you'),
                                style: theme.textTheme.titleLarge?.copyWith(
                                  fontWeight: FontWeight.w900,
                                ),
                              ),
                            ),
                            if (_nearbyProviders.isNotEmpty)
                              TextButton.icon(
                                onPressed: _openNearbyMap,
                                icon: const Icon(Icons.map_outlined, size: 18),
                                label: Text(tr('الخريطة', 'Map')),
                              ),
                          ],
                        ),
                        const SizedBox(height: 3),
                        Text(
                          tr('خيارات موثّقة مرتبة حسب التوفر والتقييم', 'Verified options, prioritized by availability and rating'),
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: cs.onSurfaceVariant,
                          ),
                        ),
                        const SizedBox(height: 12),
                        SizedBox(
                          height: 218,
                          child: _nearbyLoading
                              ? const Row(
                                  children: [
                                    Expanded(child: Shimmer(height: 218)),
                                    SizedBox(width: 12),
                                    Expanded(child: Shimmer(height: 218)),
                                  ],
                                )
                              : _lat == null
                                  ? _NearbyEmptyCard(
                                      icon: Icons.location_off_outlined,
                                      title: tr('حدد موقعك لعرض الأقرب', 'Set your location to see nearby providers'),
                                      subtitle: tr(
                                        'يمكنك تصفح جميع التصنيفات دون مشاركة موقعك.',
                                        'You can browse all categories without sharing your location.',
                                      ),
                                      actionLabel: tr('تحديد الموقع', 'Set location'),
                                      onAction: () async {
                                        final ok = await _ensureLocation(refresh: true);
                                        if (ok) await _loadNearbyProviders();
                                      },
                                    )
                                  : _nearbyError != null
                                      ? _NearbyEmptyCard(
                                          icon: Icons.wifi_off_rounded,
                                          title: _nearbyError!,
                                          subtitle: tr('تحقق من الاتصال وحاول مجدداً.', 'Check your connection and try again.'),
                                          actionLabel: tr('إعادة المحاولة', 'Retry'),
                                          onAction: _loadNearbyProviders,
                                        )
                                      : featured.isEmpty
                                          ? _NearbyEmptyCard(
                                              icon: Icons.travel_explore_rounded,
                                              title: tr('لا يوجد مقدمو خدمة قريبون حالياً', 'No nearby providers yet'),
                                              subtitle: tr(
                                                'استكشف التصنيفات لعرض مقدمي الخدمة في مناطق أخرى.',
                                                'Explore categories to find providers in other areas.',
                                              ),
                                            )
                                          : ListView.separated(
                                              scrollDirection: Axis.horizontal,
                                              itemCount: featured.length,
                                              separatorBuilder: (_, __) => const SizedBox(width: 12),
                                              itemBuilder: (context, index) {
                                                final provider = featured[index];
                                                return SizedBox(
                                                  width: 278,
                                                  child: _HomeProviderCard(
                                                    provider: provider,
                                                    onRequest: () => _requestProvider(provider),
                                                    onProfile: () {
                                                      Navigator.push(
                                                        context,
                                                        SmoothPageRoute<void>(
                                                          builder: (_) => ProviderProfileScreen(
                                                            provider: provider,
                                                            onRequest: () => _requestProvider(provider),
                                                          ),
                                                        ),
                                                      );
                                                    },
                                                  ),
                                                );
                                              },
                                            ),
                        ),
                        const SizedBox(height: 26),

                        // Service categories.
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                tr('استكشف الخدمات', 'Explore services'),
                                style: theme.textTheme.titleLarge?.copyWith(
                                  fontWeight: FontWeight.w900,
                                ),
                              ),
                            ),
                            Text(
                              tr('${categories.length} خدمات', '${categories.length} services'),
                              style: theme.textTheme.labelMedium?.copyWith(
                                color: cs.onSurfaceVariant,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 4),
                        Text(
                          tr('اختر التخصص المناسب لاحتياجك', 'Choose the service that fits your needs'),
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: cs.onSurfaceVariant,
                          ),
                        ),
                        const SizedBox(height: 13),
                      ],
                    ],
                  ),
                ),
              ),

              if (categories.isEmpty)
                SliverFillRemaining(
                  hasScrollBody: false,
                  child: Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.search_off_rounded, size: 48, color: cs.onSurfaceVariant),
                          const SizedBox(height: 10),
                          Text(
                            tr('لا توجد خدمات مطابقة', 'No matching services'),
                            style: const TextStyle(fontWeight: FontWeight.w800),
                          ),
                          TextButton(
                            onPressed: () => setState(() => _query = ''),
                            child: Text(tr('عرض جميع الخدمات', 'Show all services')),
                          ),
                        ],
                      ),
                    ),
                  ),
                )
              else
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(18, 0, 18, 28),
                  sliver: SliverGrid(
                    delegate: SliverChildBuilderDelegate(
                      (context, index) {
                        final category = categories[index];
                        return _HomeCategoryCard(
                          category: category,
                          onTap: () => _openCategory(category),
                        );
                      },
                      childCount: categories.length,
                    ),
                    gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: 2,
                      mainAxisSpacing: 12,
                      crossAxisSpacing: 12,
                      childAspectRatio: 1.58,
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _NearbyEmptyCard extends StatelessWidget {
  const _NearbyEmptyCard({
    required this.icon,
    required this.title,
    required this.subtitle,
    this.actionLabel,
    this.onAction,
  });
  final IconData icon;
  final String title;
  final String subtitle;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
        color: colors.surfaceContainerHighest.withValues(alpha: .45),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: colors.outlineVariant.withValues(alpha: .6)),
      ),
      child: Row(children: [
        Icon(icon, color: colors.secondary, size: 30),
        const SizedBox(width: 12),
        Expanded(child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(title, style: const TextStyle(fontWeight: FontWeight.w800)),
          const SizedBox(height: 3),
          Text(subtitle, maxLines: 2, overflow: TextOverflow.ellipsis, style: Theme.of(context).textTheme.bodySmall?.copyWith(color: colors.onSurfaceVariant)),
        ])),
        if (actionLabel != null && onAction != null) ...[
          const SizedBox(width: 8),
          TextButton(onPressed: onAction, child: Text(actionLabel!)),
        ],
      ]),
    );
  }
}


class _HomeCategoryCard extends StatelessWidget {
  const _HomeCategoryCard({
    required this.category,
    required this.onTap,
  });

  final ServiceCategory category;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final colors = AppColors.serviceColors(category.id);

    return Material(
      color: cs.surface,
      borderRadius: BorderRadius.circular(20),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(20),
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: cs.outlineVariant.withValues(alpha: .55)),
          ),
          child: Row(
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  gradient: AppColors.serviceGradient(category.id),
                  borderRadius: BorderRadius.circular(15),
                ),
                alignment: Alignment.center,
                child: Text(category.emoji, style: const TextStyle(fontSize: 23)),
              ),
              const SizedBox(width: 11),
              Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      category.title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      tr('عرض الفنيين', 'View providers'),
                      style: TextStyle(
                        color: cs.onSurfaceVariant,
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
              Icon(Icons.chevron_right_rounded, color: colors.first, size: 20),
            ],
          ),
        ),
      ),
    );
  }
}

class _HomeProviderCard extends StatelessWidget {
  const _HomeProviderCard({
    required this.provider,
    required this.onRequest,
    required this.onProfile,
  });

  final ProviderItem provider;
  final VoidCallback onRequest;
  final VoidCallback onProfile;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final colors = AppColors.serviceColors(provider.service);
    final initial = provider.name.trim().isEmpty ? '?' : provider.name.trim().substring(0, 1);
    final category = ServiceCatalog.titleOf(provider.service);

    return Card(
      clipBehavior: Clip.antiAlias,
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 46,
                  height: 46,
                  decoration: BoxDecoration(
                    gradient: AppColors.serviceGradient(provider.service),
                    borderRadius: BorderRadius.circular(15),
                  ),
                  alignment: Alignment.center,
                  child: Text(
                    initial,
                    style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: 19),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        provider.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 14),
                      ),
                      Text(
                        category,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(color: cs.onSurfaceVariant, fontSize: 11),
                      ),
                    ],
                  ),
                ),
                if (provider.verified)
                  const Icon(Icons.verified_rounded, color: AppColors.sky, size: 20),
              ],
            ),
            const Spacer(),
            Row(
              children: [
                const Icon(Icons.star_rounded, color: AppColors.sun, size: 17),
                const SizedBox(width: 3),
                Text(
                  provider.ratingCount == 0 ? tr('جديد', 'New') : provider.rating.toStringAsFixed(1),
                  style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 12),
                ),
                const SizedBox(width: 10),
                Icon(Icons.location_on_outlined, color: cs.onSurfaceVariant, size: 15),
                Text(
                  provider.distanceKm == null
                      ? provider.city
                      : '${provider.distanceKm!.toStringAsFixed(1)} ${tr('كم', 'km')}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(color: cs.onSurfaceVariant, fontSize: 11),
                ),
                const Spacer(),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
                  decoration: BoxDecoration(
                    color: (provider.available ? const Color(0xFF27966F) : cs.outline)
                        .withValues(alpha: .12),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    provider.available ? tr('متاح', 'Available') : tr('غير متاح', 'Unavailable'),
                    style: TextStyle(
                      color: provider.available ? const Color(0xFF27966F) : cs.onSurfaceVariant,
                      fontSize: 10,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 11),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: onProfile,
                    style: OutlinedButton.styleFrom(
                      visualDensity: VisualDensity.compact,
                      padding: const EdgeInsets.symmetric(vertical: 9),
                    ),
                    child: Text(tr('الملف الشخصي', 'Profile')),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: FilledButton(
                    onPressed: provider.available ? onRequest : null,
                    style: FilledButton.styleFrom(
                      visualDensity: VisualDensity.compact,
                      padding: const EdgeInsets.symmetric(vertical: 9),
                    ),
                    child: Text(tr('اطلب الخدمة', 'Request')),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
