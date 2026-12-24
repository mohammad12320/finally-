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
import '../../core/ui/quick_settings_sheet.dart';
import '../maps/map_utils.dart';
import '../maps/providers_map_screen.dart';
import '../../data/repositories/provider_repository.dart';
import '../../data/models/service_catalog.dart';
import '../providers/providers_tab.dart';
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
    final colors = theme.colorScheme;
    final query = _query.trim().toLowerCase();
    final items = ServiceCatalog.all
        .where((s) => query.isEmpty || s.titleAr.contains(query) || s.titleEn.toLowerCase().contains(query))
        .toList();
    final userName = FirebaseAuth.instance.currentUser?.displayName?.trim();

    Localizations.localeOf(context); // rebuild when the language changes

    return Directionality(
      textDirection: LocaleController.isArabic ? TextDirection.rtl : TextDirection.ltr,
      child: Scaffold(
        appBar: AppBar(
          titleSpacing: 18,
          title: Row(children: [
            Container(
              width: 42,
              height: 42,
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [Color(0xFF142B4A), Color(0xFF0F9D98)],
                  begin: Alignment.topRight,
                  end: Alignment.bottomLeft,
                ),
                borderRadius: BorderRadius.circular(14),
              ),
              child: const Icon(Icons.handyman_rounded, color: Colors.white, size: 23),
            ),
            const SizedBox(width: 11),
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(tr('أنجز لي', 'Anjezli'), style: TextStyle(fontWeight: FontWeight.w900, fontSize: 19)),
              Text(tr('خدمات تثق بها', 'Services you trust'), style: theme.textTheme.labelSmall?.copyWith(color: colors.onSurfaceVariant)),
            ])),
          ]),
          actions: [
            IconButton.filledTonal(
              tooltip: tr('اللغة', 'Language'),
              onPressed: () => showLanguageSheet(context),
              icon: const Icon(Icons.language),
            ),
            const SizedBox(width: 4),
            IconButton.filledTonal(
              tooltip: tr('المظهر', 'Theme'),
              onPressed: () => showThemeSheet(context),
              icon: const Icon(Icons.brightness_6_outlined),
            ),
            const SizedBox(width: 12),
          ],
        ),
        body: CustomScrollView(
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          slivers: [
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(18, 12, 18, 0),
              sliver: SliverToBoxAdapter(
                child: FadeSlideIn(child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      userName == null || userName.isEmpty ? tr('أهلاً بك', 'Welcome') : tr('أهلاً، ${userName.split(' ').first}', 'Hello, ${userName.split(' ').first}'),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.headlineMedium?.copyWith(
                        fontWeight: FontWeight.w300,
                        fontSize: 26,
                        color: colors.primary,
                      ),
                    ),
                    const SizedBox(height: 5),
                    Text(tr('خلّص شغلك بسهولة… اطلب الخدمة المناسبة', 'Get it done easily. Request the right service'),
                      style: theme.textTheme.bodyMedium?.copyWith(color: colors.onSurfaceVariant)),
                    const SizedBox(height: 18),
                    TextField(
                      onChanged: (value) => setState(() => _query = value),
                      textInputAction: TextInputAction.search,
                      decoration: InputDecoration(
                        hintText: tr('ابحث عن سبّاك، نجّار، كهربائي…', 'Search plumber, carpenter, electrician…'),
                        prefixIcon: const Icon(Icons.search_rounded),
                        suffixIcon: _query.isEmpty ? null : IconButton(
                          tooltip: tr('مسح البحث', 'Clear search'),
                          onPressed: () => setState(() => _query = ''),
                          icon: const Icon(Icons.close_rounded),
                        ),
                      ),
                    ),
                    if (query.isEmpty) ...[
                    const SizedBox(height: 18),
                    if (_lat == null) ...[
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(19),
                      decoration: BoxDecoration(
                        gradient: AppColors.brand,
                        borderRadius: BorderRadius.circular(24),
                        boxShadow: [BoxShadow(color: const Color(0xFF0B7773).withValues(alpha: .16), blurRadius: 22, offset: const Offset(0, 10))],
                      ),
                      child: Stack(children: [
                        PositionedDirectional(end: -8, bottom: -22,
                          child: Floaty(distance: 5, child: Icon(Icons.home_repair_service_rounded, size: 112, color: Colors.white.withValues(alpha: .10)))),
                        Row(children: [
                          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                              decoration: BoxDecoration(color: Colors.white.withValues(alpha: .13), borderRadius: BorderRadius.circular(30)),
                              child: Text(tr('خدمات حولك', 'Services around you'), style: TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w700)),
                            ),
                            const SizedBox(height: 10),
                            Text(tr('محتاج فني؟\nإحنا بنسهّلها عليك', 'Need a pro?\nWe make it easy'),
                              style: TextStyle(color: Colors.white, fontSize: 20, height: 1.35, fontWeight: FontWeight.w900)),
                            const SizedBox(height: 7),
                            Text(
                              _lat == null ? tr('فعّل موقعك لتشوف المسافة لمقدمي الخدمة القريبين', 'Turn on location to see distances') : tr('موقعك جاهز — اعثر على مقدم الخدمة الأقرب', 'Location ready. Find the nearest provider'),
                              style: const TextStyle(color: Colors.white70, fontSize: 11, height: 1.5),
                            ),
                            const SizedBox(height: 13),
                            FilledButton.tonalIcon(
                              style: FilledButton.styleFrom(
                                backgroundColor: Colors.white,
                                foregroundColor: const Color(0xFF142B4A),
                                visualDensity: VisualDensity.compact,
                              ),
                              onPressed: _locationLoading ? null : () async {
                                final ok = await _ensureLocation(refresh: true);
                                if (ok) await _loadNearbyProviders();
                              },
                              icon: _locationLoading
                                  ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
                                  : Icon(_lat == null ? Icons.location_on_rounded : Icons.check_circle_rounded, size: 17),
                              label: Text(_locationLoading ? tr('جارٍ تحديد الموقع', 'Locating') : _lat == null ? tr('تحديد موقعي', 'Set my location') : tr('تم تحديد الموقع', 'Location set')),
                            ),
                          ])),
                        ]),
                      ]),
                    ),
                    ],
                    const SizedBox(height: 22),
                    Row(children: [
                      Expanded(child: Text(tr('الأقرب إليك', 'Nearest to you'), style: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w900))),
                      if (_nearbyProviders.isNotEmpty) TextButton.icon(
                        onPressed: _openNearbyMap,
                        icon: const Icon(Icons.map_rounded, size: 17),
                        label: Text(tr('الخريطة', 'Map')),
                      ),
                      if (_lat != null) TextButton.icon(
                        onPressed: _nearbyLoading || _locationLoading ? null : () async {
                          await _ensureLocation(refresh: true);
                          await _loadNearbyProviders();
                        },
                        icon: const Icon(Icons.refresh_rounded, size: 17),
                        label: Text(tr('تحديث', 'Refresh')),
                      ),
                    ]),
                    const SizedBox(height: 4),
                    Text(tr('مقدمو خدمة موثّقون بالقرب من موقعك', 'Verified providers near your location'), style: theme.textTheme.bodySmall?.copyWith(color: colors.onSurfaceVariant)),
                    const SizedBox(height: 11),
                    SizedBox(
                      height: _nearbyLoading || _nearbyProviders.isNotEmpty ? 172 : 100,
                      child: _nearbyLoading
                          ? const Row(children: [
                              Expanded(child: Shimmer(height: 172)),
                              SizedBox(width: 10),
                              Expanded(child: Shimmer(height: 172)),
                            ])
                          : _lat == null
                              ? _NearbyEmptyCard(
                                  icon: Icons.location_off_rounded,
                                  title: tr('فعّل موقعك لاكتشاف الأقرب', 'Turn on location to discover'),
                                  subtitle: tr('لن نمنعك من استخدام التطبيق إذا رفضت مشاركة الموقع.', 'You can use the app without sharing location.'),
                                  actionLabel: tr('تحديد موقعي', 'Set my location'),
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
                                  : _nearbyProviders.isEmpty
                                      ? _NearbyEmptyCard(
                                          icon: Icons.travel_explore_rounded,
                                          title: tr('لا يوجد مزود قريب حالياً', 'No providers nearby yet'),
                                          subtitle: tr('جرّب تصفح التصنيفات لرؤية جميع مقدمي الخدمة.', 'Browse categories to see all providers.'),
                                        )
                                      : ListView.separated(
                                          scrollDirection: Axis.horizontal,
                                          itemCount: _nearbyProviders.length,
                                          separatorBuilder: (_, __) => const SizedBox(width: 10),
                                          itemBuilder: (context, index) {
                                            final provider = _nearbyProviders[index];
                                            return FadeSlideIn.staggered(index: index, offset: const Offset(24, 0), child: SizedBox(
                                              width: 258,
                                              child: Card(
                                                elevation: 0,
                                                clipBehavior: Clip.antiAlias,
                                                shape: RoundedRectangleBorder(
                                                  borderRadius: BorderRadius.circular(20),
                                                  side: BorderSide(color: colors.outlineVariant.withValues(alpha: .65)),
                                                ),
                                                child: Padding(
                                                  padding: const EdgeInsets.all(13),
                                                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                                    Row(children: [
                                                      GradientBadge(
                                                        gradient: AppColors.serviceGradient(provider.service),
                                                        size: 42,
                                                        radius: 14,
                                                        child: Text(provider.name.isEmpty ? '؟' : provider.name.substring(0, 1), style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: 18)),
                                                      ),
                                                      const SizedBox(width: 9),
                                                      Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                                        Text(provider.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w900)),
                                                        Text(ServiceCatalog.titleOf(provider.service), maxLines: 1, overflow: TextOverflow.ellipsis, style: theme.textTheme.labelSmall?.copyWith(color: colors.onSurfaceVariant)),
                                                      ])),
                                                      if (provider.verified) Icon(Icons.verified_rounded, color: colors.secondary, size: 19),
                                                    ]),
                                                    const Spacer(),
                                                    Row(children: [
                                                      const Icon(Icons.star_rounded, color: Colors.amber, size: 17),
                                                      Text(provider.ratingCount == 0 ? tr(' جديد', ' New') : ' ${provider.rating.toStringAsFixed(1)}'),
                                                      const SizedBox(width: 10),
                                                      Icon(Icons.near_me_rounded, color: colors.secondary, size: 15),
                                                      Text(' ${provider.distanceKm?.toStringAsFixed(1) ?? '—'} ${tr("كم", "km")}'),
                                                      const Spacer(),
                                                      Text(provider.available ? tr('متاح الآن', 'Available') : tr('غير متاح', 'Unavailable'), style: TextStyle(color: provider.available ? Colors.green : colors.onSurfaceVariant, fontSize: 11, fontWeight: FontWeight.w700)),
                                                    ]),
                                                    const SizedBox(height: 8),
                                                    Row(children: [
                                                      Expanded(child: FilledButton.icon(
                                                        onPressed: () => _requestProvider(provider),
                                                        icon: const Icon(Icons.handyman_rounded, size: 16),
                                                        label: Text(tr('اطلبه', 'Request')),
                                                        style: FilledButton.styleFrom(visualDensity: VisualDensity.compact),
                                                      )),
                                                      const SizedBox(width: 7),
                                                      IconButton.outlined(
                                                        tooltip: tr('الاتجاهات على Google Maps', 'Directions in Google Maps'),
                                                        onPressed: () => _openProviderOnMaps(provider),
                                                        icon: const Icon(Icons.directions_rounded, size: 19),
                                                        visualDensity: VisualDensity.compact,
                                                      ),
                                                    ]),
                                                  ]),
                                                ),
                                              ),
                                            ));
                                          },
                                        ),
                    ),
                    const SizedBox(height: 22),
                    ],
                    const SizedBox(height: 23),
                    Row(children: [
                      Expanded(child: Text(tr('اكتشف الخدمات', 'Explore services'), style: theme.textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w300, fontSize: 26))),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                        decoration: BoxDecoration(color: colors.secondary.withValues(alpha: .10), borderRadius: BorderRadius.circular(30)),
                        child: Text(tr('${items.length} تصنيفات', '${items.length} categories'), style: theme.textTheme.labelSmall?.copyWith(color: colors.secondary, fontWeight: FontWeight.w800)),
                      ),
                    ]),
                    const SizedBox(height: 5),
                    Text(tr('اختار التصنيف، وشوف مقدمي الخدمة المتاحين', 'Pick a category to see available providers'),
                      style: theme.textTheme.bodySmall?.copyWith(color: colors.onSurfaceVariant)),
                    const SizedBox(height: 13),
                  ],
                )),
              ),
            ),
            if (items.isEmpty)
              SliverFillRemaining(
                hasScrollBody: false,
                child: Center(child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(mainAxisSize: MainAxisSize.min, children: [
                    Icon(Icons.search_off_rounded, size: 54, color: colors.onSurfaceVariant),
                    const SizedBox(height: 10),
                    Text(tr('ما لقينا تصنيف بهذا الاسم', 'No category with that name'), style: TextStyle(fontWeight: FontWeight.w800)),
                    const SizedBox(height: 5),
                    Text(tr('جرّب كلمة ثانية أو اعرض كل الخدمات', 'Try another word or show all services'), style: TextStyle(color: colors.onSurfaceVariant)),
                    TextButton(onPressed: () => setState(() => _query = ''), child: Text(tr('عرض كل الخدمات', 'Show all services'))),
                  ]),
                )),
              )
            else
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(18, 0, 18, 28),
                sliver: SliverList(
                  delegate: SliverChildListDelegate(_metroRows(items)),
                ),
              ),
          ],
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
