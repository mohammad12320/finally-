import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:geolocator/geolocator.dart';

import '../../core/utils/location_helper.dart';
import '../../data/repositories/request_repository.dart';

/// Streams the provider's position to Firestore while a request is
/// `on_the_way`, so the customer sees the provider approaching on the map.
///
/// Foreground only: it runs while the app is open (no background location
/// permission is requested, which keeps store review simple).
class LiveTrackingService {
  LiveTrackingService._();
  static final LiveTrackingService instance = LiveTrackingService._();

  final RequestRepository _repo = RequestRepository();
  StreamSubscription<Position>? _sub;
  String? _requestId;
  DateTime _lastSent = DateTime.fromMillisecondsSinceEpoch(0);

  /// Request currently being broadcast (null when idle).
  final ValueNotifier<String?> active = ValueNotifier<String?>(null);

  bool isTracking(String requestId) => _requestId == requestId;

  /// Returns null on success or a user-facing message when it could not start.
  Future<String?> start(String requestId) async {
    if (_requestId == requestId && _sub != null) return null;
    await stop();
    final failure = await LocationHelper.ensurePermission();
    if (failure != null) {
      return 'فعّل الموقع ليتمكن العميل من تتبّعك على الخريطة.';
    }
    _requestId = requestId;
    active.value = requestId;
    _lastSent = DateTime.fromMillisecondsSinceEpoch(0);
    try {
      _sub = Geolocator.getPositionStream(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
          distanceFilter: 15,
        ),
      ).listen(
        _onPosition,
        onError: (Object _) {
          // GPS hiccup: keep the subscription, the next fix will resume.
        },
      );
    } catch (_) {
      _requestId = null;
      active.value = null;
      return 'تعذّر بدء مشاركة الموقع.';
    }
    // Send a first fix immediately so the customer does not wait for movement.
    unawaited(_sendCurrent());
    return null;
  }

  Future<void> _sendCurrent() async {
    final res = await LocationHelper.current();
    final pos = res.position;
    if (pos != null) await _onPosition(pos);
  }

  Future<void> _onPosition(Position pos) async {
    final id = _requestId;
    if (id == null) return;
    final now = DateTime.now();
    if (now.difference(_lastSent) < const Duration(seconds: 4)) return;
    _lastSent = now;
    try {
      await _repo.publishProviderLocation(
        requestId: id,
        lat: pos.latitude,
        lng: pos.longitude,
        heading: pos.heading,
      );
    } catch (_) {
      // Most likely the status changed (rules reject the write): stop quietly.
      if (_requestId == id) await stop(clear: false);
    }
  }

  Future<void> stop({bool clear = true}) async {
    final id = _requestId;
    await _sub?.cancel();
    _sub = null;
    _requestId = null;
    active.value = null;
    if (clear && id != null) {
      await _repo.clearProviderLocation(id);
    }
  }
}
