import 'package:geocoding/geocoding.dart';
import 'package:geolocator/geolocator.dart';

enum LocationFailure { serviceOff, denied, deniedForever, error }

class LocationResult {
  final Position? position;
  final LocationFailure? failure;
  const LocationResult.ok(Position this.position) : failure = null;
  const LocationResult.fail(LocationFailure this.failure) : position = null;

  bool get ok => position != null;

  String get message {
    switch (failure) {
      case LocationFailure.serviceOff:
        return 'خدمة الموقع (GPS) مغلقة. شغّلها من إعدادات الجهاز.';
      case LocationFailure.denied:
        return 'نحتاج إذن الموقع لنعرض لك الأقرب.';
      case LocationFailure.deniedForever:
        return 'إذن الموقع مرفوض. فعّله من إعدادات التطبيق.';
      case LocationFailure.error:
        return 'تعذّر تحديد موقعك. حاول مرة ثانية.';
      case null:
        return '';
    }
  }
}

/// One place for permission handling + reading the device position.
class LocationHelper {
  LocationHelper._();

  static Future<LocationFailure?> ensurePermission() async {
    try {
      if (!await Geolocator.isLocationServiceEnabled()) {
        return LocationFailure.serviceOff;
      }
      var perm = await Geolocator.checkPermission();
      if (perm == LocationPermission.denied) {
        perm = await Geolocator.requestPermission();
      }
      if (perm == LocationPermission.denied) return LocationFailure.denied;
      if (perm == LocationPermission.deniedForever) {
        return LocationFailure.deniedForever;
      }
      return null;
    } catch (_) {
      return LocationFailure.error;
    }
  }

  static Future<LocationResult> current() async {
    final failure = await ensurePermission();
    if (failure != null) return LocationResult.fail(failure);
    try {
      final pos = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
          timeLimit: Duration(seconds: 15),
        ),
      );
      return LocationResult.ok(pos);
    } catch (_) {
      return const LocationResult.fail(LocationFailure.error);
    }
  }

  /// Human readable address for a map point (best effort, may return null).
  static Future<String?> addressFor(double lat, double lng) async {
    try {
      final marks =
          await placemarkFromCoordinates(lat, lng);
      if (marks.isEmpty) return null;
      final p = marks.first;
      final parts = <String>[
        if ((p.street ?? '').trim().isNotEmpty) p.street!.trim(),
        if ((p.subLocality ?? '').trim().isNotEmpty) p.subLocality!.trim(),
        if ((p.locality ?? '').trim().isNotEmpty) p.locality!.trim(),
      ];
      final unique = <String>[];
      for (final part in parts) {
        if (!unique.contains(part)) unique.add(part);
      }
      if (unique.isEmpty) return null;
      return unique.join('، ');
    } catch (_) {
      return null;
    }
  }
}
