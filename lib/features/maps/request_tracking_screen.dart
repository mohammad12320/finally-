import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import '../../core/ui/glyph.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/ui/app_colors.dart';
import '../../core/ui/motion.dart';
import '../../core/ui/widgets.dart';
import '../../core/utils/geohash.dart';
import '../../core/utils/location_helper.dart';
import '../../data/models/service_catalog.dart';
import '../../data/models/service_request.dart';
import '../../data/repositories/request_repository.dart';
import '../chat/request_chat_screen.dart';
import '../requests/request_actions.dart';
import 'live_tracking_service.dart';
import 'map_utils.dart';

/// Live map shared by the customer and the technician of one request:
/// the customer sees the technician approaching, the technician sees where to go.
class RequestTrackingScreen extends StatefulWidget {
  const RequestTrackingScreen({super.key, required this.request});
  final ServiceRequest request;

  @override
  State<RequestTrackingScreen> createState() => _RequestTrackingScreenState();
}

class _RequestTrackingScreenState extends State<RequestTrackingScreen>
    with TickerProviderStateMixin {
  final RequestRepository _repo = RequestRepository();
  final MapController _map = MapController();
  late final MapAnimator _animator = MapAnimator(this);
  bool _ready = false;
  LatLng? _myPos;

  late ServiceRequest _req = widget.request;
  LatLng? _dest;
  String? _addressText;
  bool _addressLoaded = false;
  ProviderLocation? _prov;
  String? _otherPhone;
  bool _autoFit = true;
  bool _busy = false;
  DateTime _lastFit = DateTime.fromMillisecondsSinceEpoch(0);

  StreamSubscription<ServiceRequest?>? _reqSub;
  StreamSubscription<ProviderLocation?>? _locSub;
  Timer? _ticker;

  String get _uid => FirebaseAuth.instance.currentUser?.uid ?? '';
  bool get _isCustomer => _uid == _req.customerId;
  bool get _isProvider => _uid == _req.providerId;
  RequestStatus get _status => _req.effectiveStatus;
  bool get _sharing =>
      _status == RequestStatus.onTheWay || _status == RequestStatus.arrived;

  @override
  void initState() {
    super.initState();
    _loadAddress();
    _loadPhone();
    if (_isProvider) _prepareMyLocation();
    _reqSub = _repo.watchRequest(widget.request.id).listen(
      (r) {
        if (r == null || !mounted) return;
        setState(() => _req = r);
        _syncLocationSubscription();
        _resumeSharingIfNeeded();
        if (!_addressLoaded && r.isLive) _loadAddress();
      },
      onError: (Object _) {},
    );
    _syncLocationSubscription();
    _resumeSharingIfNeeded();
    // Refresh the "last update" label.
    _ticker = Timer.periodic(const Duration(seconds: 15), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _reqSub?.cancel();
    _locSub?.cancel();
    _ticker?.cancel();
    _animator.dispose();
    _map.dispose();
    super.dispose();
  }

  Future<void> _prepareMyLocation() async {
    final res = await LocationHelper.current();
    final pos = res.position;
    if (!mounted || pos == null) return;
    setState(() => _myPos = LatLng(pos.latitude, pos.longitude));
  }

  /// If the technician reopens the app while on the way, continue sharing.
  void _resumeSharingIfNeeded() {
    if (_isProvider && _status == RequestStatus.onTheWay) {
      unawaited(LiveTrackingService.instance.start(_req.id));
    }
  }

  void _syncLocationSubscription() {
    if (_sharing) {
      _locSub ??= _repo.watchProviderLocation(_req.id).listen(
        (loc) {
          if (!mounted) return;
          setState(() => _prov = loc);
          if (loc != null) _maybeFit();
        },
        onError: (Object _) {},
      );
    } else if (_locSub != null) {
      _locSub?.cancel();
      _locSub = null;
      if (mounted) setState(() => _prov = null);
    }
  }

  Future<void> _loadAddress() async {
    if (!_req.isLive) return;
    final a = await _repo.fetchAddress(_req.id);
    if (!mounted) return;
    _addressLoaded = a != null;
    final lat = (a?['lat'] as num?)?.toDouble();
    final lng = (a?['lng'] as num?)?.toDouble();
    setState(() {
      _addressText = a?['address'] as String?;
      if (lat != null && lng != null && isValidPoint(lat, lng)) {
        _dest = LatLng(lat, lng);
      }
    });
    _fit(force: true);
  }

  Future<void> _loadPhone() async {
    if (!_req.isLive) return;
    final phone =
        await _repo.fetchSharedPhone(_req.id, isProviderPhone: _isCustomer);
    if (mounted) setState(() => _otherPhone = phone);
  }

  List<LatLng> get _points => [
        if (_dest != null) _dest!,
        if (_prov != null) LatLng(_prov!.lat, _prov!.lng),
      ];

  void _maybeFit() {
    if (!_autoFit) return;
    if (DateTime.now().difference(_lastFit) < const Duration(seconds: 8))
      return;
    _fit();
  }

  void _fit({bool force = false}) {
    if (!force && !_autoFit) return;
    _lastFit = DateTime.now();
    if (!_ready) return;
    fitMapTo(
      _map,
      _points,
      insets: const EdgeInsets.fromLTRB(60, 120, 60, 340),
      singlePointZoom: 16,
    );
  }

  double? get _distanceKm {
    final d = _dest;
    final p = _prov;
    if (d == null || p == null) return null;
    return GeoHash.distanceKm(p.lat, p.lng, d.latitude, d.longitude);
  }

  String? get _etaText {
    final km = _distanceKm;
    if (km == null || _status != RequestStatus.onTheWay) return null;
    final minutes = (km / 30 * 60).ceil();
    return minutes <= 1 ? 'يصل خلال دقيقة تقريباً' : 'يصل خلال ~$minutes دقيقة';
  }

  String _agoText(DateTime? t) {
    if (t == null) return 'بانتظار الموقع…';
    final s = DateTime.now().difference(t).inSeconds;
    if (s < 10) return 'محدّث الآن';
    if (s < 60) return 'آخر تحديث قبل $s ث';
    return 'آخر تحديث قبل ${s ~/ 60} د';
  }

  List<Marker> _markers() {
    final out = <Marker>[];
    final me = _myPos;
    if (_isProvider && me != null && _prov == null) {
      out.add(Marker(
        point: me,
        width: 22,
        height: 22,
        child: const MyLocationDot(),
      ));
    }
    final d = _dest;
    if (d != null) {
      out.add(Marker(
        point: d,
        width: 60,
        height: 74,
        alignment: Alignment.topCenter,
        child: const PinMarker(
            color: Color(0xFF2E9E88), label: '🏠', selected: true),
      ));
    }
    final p = _prov;
    if (p != null) {
      final cat = ServiceCatalog.all.firstWhere(
        (c) => c.id == _req.serviceId,
        orElse: () => ServiceCatalog.all.first,
      );
      out.add(Marker(
        point: LatLng(p.lat, p.lng),
        width: 60,
        height: 74,
        alignment: Alignment.topCenter,
        child: PinMarker(
          color: AppColors.serviceColors(_req.serviceId).first,
          label: 'svc:${cat.id}',
          selected: true,
        ),
      ));
    }
    return out;
  }

  List<Polyline> _lines() {
    final d = _dest;
    final p = _prov;
    if (d == null || p == null) return const <Polyline>[];
    return [
      Polyline(
        points: [LatLng(p.lat, p.lng), d],
        color: AppColors.violet,
        strokeWidth: 5,
        pattern: StrokePattern.dashed(segments: const [14.0, 10.0]),
      ),
    ];
  }

  List<CircleMarker> _circles() {
    final d = _dest;
    if (d == null) return const <CircleMarker>[];
    return [
      CircleMarker(
        point: d,
        radius: 90,
        useRadiusInMeter: true,
        color: AppColors.teal.withValues(alpha: .16),
        borderColor: AppColors.teal.withValues(alpha: .6),
        borderStrokeWidth: 2,
      ),
    ];
  }

  String get _headline {
    switch (_status) {
      case RequestStatus.accepted:
        return _isCustomer ? 'تم قبول طلبك' : 'جاهز للانطلاق؟';
      case RequestStatus.onTheWay:
        return _isCustomer ? 'الفني في الطريق إليك' : 'موقعك مشارَك مع العميل';
      case RequestStatus.arrived:
        return _isCustomer ? 'وصل الفني إلى موقعك' : 'وصلت إلى موقع العميل';
      case RequestStatus.completed:
        return 'اكتملت الخدمة';
      default:
        return _req.arabicStatusLabel;
    }
  }

  String get _subline {
    switch (_status) {
      case RequestStatus.accepted:
        return _isCustomer
            ? 'سيظهر الفني على الخريطة فور انطلاقه.'
            : 'اضغط «أنا في الطريق» ليرى العميل موقعك مباشرة.';
      case RequestStatus.onTheWay:
        return _etaText ?? _agoText(_prov?.updatedAt);
      case RequestStatus.arrived:
        return 'يمكنكما التواصل عبر المحادثة أو الاتصال.';
      default:
        return '';
    }
  }

  Future<void> _call() async {
    final phone = _otherPhone;
    if (phone == null || phone.isEmpty) {
      showAppSnack(context, 'رقم الهاتف غير متاح', error: true);
      return;
    }
    final ok = await launchUrl(Uri(scheme: 'tel', path: phone));
    if (!ok && mounted)
      showAppSnack(context, 'تعذّر فتح تطبيق الاتصال', error: true);
  }

  Future<void> _navigate() async {
    final d = _dest;
    bool ok;
    if (d != null) {
      ok = await MapLinks.directions(d.latitude, d.longitude);
    } else if ((_addressText ?? '').isNotEmpty) {
      ok = await MapLinks.search(_addressText!);
    } else {
      ok = false;
    }
    if (!ok && mounted)
      showAppSnack(context, 'تعذّر فتح تطبيق الخرائط', error: true);
  }

  Future<void> _advance() async {
    if (_busy) return;
    setState(() => _busy = true);
    await RequestActions.advance(context, _req);
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final cs = Theme.of(context).colorScheme;
    final bottom = MediaQuery.of(context).padding.bottom;
    final live = _prov != null && !_prov!.isStale;
    final step = _isProvider ? RequestActions.nextStep(_status) : null;
    final cat = ServiceCatalog.all.firstWhere(
      (c) => c.id == _req.serviceId,
      orElse: () => ServiceCatalog.all.first,
    );
    final start = _dest ??
        (_prov != null ? LatLng(_prov!.lat, _prov!.lng) : kDefaultMapCenter);
    final km = _distanceKm;

    return Scaffold(
      body: Stack(
        children: [
          FlutterMap(
            mapController: _map,
            options: MapOptions(
              initialCenter: start,
              initialZoom: 14.5,
              minZoom: 3,
              maxZoom: 19,
              interactionOptions: const InteractionOptions(
                flags: InteractiveFlag.all & ~InteractiveFlag.rotate,
              ),
              onMapReady: () {
                _ready = true;
                _fit(force: true);
              },
              onPositionChanged: (camera, hasGesture) {
                // The user moved the map by hand: stop auto-framing.
                if (hasGesture && _autoFit) {
                  _autoFit = false;
                  WidgetsBinding.instance.addPostFrameCallback((_) {
                    if (mounted) setState(() {});
                  });
                }
              },
            ),
            children: [
              osmTileLayer(dark: dark),
              CircleLayer(circles: _circles()),
              PolylineLayer(polylines: _lines()),
              MarkerLayer(markers: _markers()),
              osmAttribution(),
            ],
          ),
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Row(
                children: [
                  Pressable(
                    onTap: () => Navigator.of(context).maybePop(),
                    child: Container(
                      width: 48,
                      height: 48,
                      decoration: BoxDecoration(
                        color: cs.surface,
                        shape: BoxShape.circle,
                        boxShadow: const [
                          BoxShadow(color: Colors.black26, blurRadius: 10)
                        ],
                      ),
                      child:
                          Icon(Icons.arrow_forward_rounded, color: cs.primary),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 14, vertical: 11),
                      decoration: BoxDecoration(
                        color: cs.surface.withValues(alpha: .95),
                        borderRadius: BorderRadius.circular(16),
                        boxShadow: const [
                          BoxShadow(color: Colors.black26, blurRadius: 10)
                        ],
                      ),
                      child: Row(
                        children: [
                          AppGlyph('svc:${cat.id}', size: 20),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              _isCustomer
                                  ? _req.providerName
                                  : _req.customerName,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style:
                                  const TextStyle(fontWeight: FontWeight.w800),
                            ),
                          ),
                          if (live) ...[
                            const PulseDot(color: Color(0xFF3AA37F), size: 7),
                            const Text(
                              'مباشر',
                              style: TextStyle(
                                color: Color(0xFF3AA37F),
                                fontWeight: FontWeight.w800,
                                fontSize: 12,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          Positioned(
            left: 14,
            bottom: 305 + bottom,
            child: Pressable(
              onTap: () {
                setState(() => _autoFit = true);
                _fit(force: true);
              },
              child: Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: cs.surface,
                  shape: BoxShape.circle,
                  boxShadow: const [
                    BoxShadow(color: Colors.black26, blurRadius: 10)
                  ],
                ),
                child: Icon(
                  _autoFit
                      ? Icons.my_location_rounded
                      : Icons.location_searching_rounded,
                  color: cs.primary,
                ),
              ),
            ),
          ),
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: FadeSlideIn(
              offset: const Offset(0, 50),
              child: Container(
                padding: EdgeInsets.fromLTRB(18, 16, 18, 14 + bottom),
                decoration: BoxDecoration(
                  color: cs.surface,
                  borderRadius:
                      const BorderRadius.vertical(top: Radius.circular(28)),
                  boxShadow: const [
                    BoxShadow(color: Colors.black26, blurRadius: 18)
                  ],
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: AnimatedSwitcher(
                            duration: const Duration(milliseconds: 300),
                            child: Column(
                              key: ValueKey(_status),
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  _headline,
                                  style: const TextStyle(
                                      fontSize: 18,
                                      fontWeight: FontWeight.w800),
                                ),
                                if (_subline.isNotEmpty) ...[
                                  const SizedBox(height: 3),
                                  Text(
                                    _subline,
                                    style: TextStyle(
                                        color: Theme.of(context).hintColor,
                                        height: 1.4),
                                  ),
                                ],
                              ],
                            ),
                          ),
                        ),
                        if (km != null && _status == RequestStatus.onTheWay)
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 12, vertical: 8),
                            decoration: BoxDecoration(
                              gradient: AppColors.aurora,
                              borderRadius: BorderRadius.circular(14),
                            ),
                            child: Text(
                              km < 1
                                  ? '${(km * 1000).round()} م'
                                  : '${km.toStringAsFixed(1)} كم',
                              style: const TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    StatusTimeline(status: _status),
                    if (_dest == null &&
                        _status != RequestStatus.completed) ...[
                      const SizedBox(height: 10),
                      Text(
                        (_addressText ?? '').isNotEmpty
                            ? 'العنوان: $_addressText'
                            : 'لم يحدد العميل نقطة على الخريطة.',
                        style: TextStyle(
                            color: Theme.of(context).hintColor, fontSize: 12.5),
                      ),
                    ],
                    const SizedBox(height: 14),
                    Row(
                      children: [
                        Expanded(
                          child: _ActionTile(
                            icon: Icons.chat_bubble_rounded,
                            label: 'محادثة',
                            onTap: () => Navigator.of(context).push(
                              SmoothPageRoute<void>(
                                builder: (_) =>
                                    RequestChatScreen(request: _req),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: _ActionTile(
                            icon: Icons.call_rounded,
                            label: 'اتصال',
                            onTap: _call,
                          ),
                        ),
                        if (_isProvider) ...[
                          const SizedBox(width: 8),
                          Expanded(
                            child: _ActionTile(
                              icon: Icons.navigation_rounded,
                              label: 'تنقّل',
                              onTap: _navigate,
                            ),
                          ),
                        ],
                      ],
                    ),
                    if (step != null) ...[
                      const SizedBox(height: 12),
                      GradientButton(
                        label: step.label,
                        icon: step.icon,
                        busy: _busy,
                        gradient: step.next == RequestStatus.completed
                            ? AppColors.fresh
                            : AppColors.brand,
                        onPressed: _advance,
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ActionTile extends StatelessWidget {
  const _ActionTile(
      {required this.icon, required this.label, required this.onTap});
  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Pressable(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 11),
        decoration: BoxDecoration(
          color: cs.primary.withValues(alpha: .12),
          borderRadius: BorderRadius.circular(16),
        ),
        child: Column(
          children: [
            Icon(icon, color: cs.primary),
            const SizedBox(height: 3),
            Text(
              label,
              style: TextStyle(
                  color: cs.primary, fontWeight: FontWeight.w800, fontSize: 12),
            ),
          ],
        ),
      ),
    );
  }
}
