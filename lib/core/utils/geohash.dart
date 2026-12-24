import 'dart:math';

class GeoHash {
  static const String _base32 = '0123456789bcdefghjkmnpqrstuvwxyz';

  static String encode(double latitude, double longitude, {int precision = 9}) {
    double minLat = -90.0, maxLat = 90.0;
    double minLon = -180.0, maxLon = 180.0;
    final buffer = StringBuffer();
    bool isEven = true;
    int bit = 0;
    int ch = 0;

    while (buffer.length < precision) {
      if (isEven) {
        final mid = (minLon + maxLon) / 2;
        if (longitude >= mid) {
          ch |= (1 << (4 - bit));
          minLon = mid;
        } else {
          maxLon = mid;
        }
      } else {
        final mid = (minLat + maxLat) / 2;
        if (latitude >= mid) {
          ch |= (1 << (4 - bit));
          minLat = mid;
        } else {
          maxLat = mid;
        }
      }
      isEven = !isEven;
      if (bit < 4) {
        bit++;
      } else {
        buffer.write(_base32[ch]);
        bit = 0;
        ch = 0;
      }
    }
    return buffer.toString();
  }

  static List<String> queryPrefixes(double latitude, double longitude, double radiusKm) {
    final int precision = radiusKm <= 2.5
        ? 6
        : radiusKm <= 20
            ? 5
            : radiusKm <= 80
                ? 4
                : 3;

    final double latDelta = radiusKm / 111.0;
    final double lonDelta = radiusKm / (111.0 * cos(latitude * pi / 180.0).abs().clamp(0.1, 1.0));

    final points = <List<double>>[
      [latitude, longitude],
      [latitude + latDelta, longitude],
      [latitude - latDelta, longitude],
      [latitude, longitude + lonDelta],
      [latitude, longitude - lonDelta],
      [latitude + latDelta, longitude + lonDelta],
      [latitude + latDelta, longitude - lonDelta],
      [latitude - latDelta, longitude + lonDelta],
      [latitude - latDelta, longitude - lonDelta],
    ];

    final prefixes = <String>{};
    for (final p in points) {
      final lat = p[0].clamp(-90.0, 90.0);
      final lon = ((p[1] + 180.0) % 360.0) - 180.0;
      prefixes.add(encode(lat, lon, precision: precision));
    }
    return prefixes.toList();
  }

  static double distanceKm(double lat1, double lon1, double lat2, double lon2) {
    const r = 6371.0;
    final dLat = (lat2 - lat1) * pi / 180.0;
    final dLon = (lon2 - lon1) * pi / 180.0;
    final a = sin(dLat / 2) * sin(dLat / 2) +
        cos(lat1 * pi / 180.0) * cos(lat2 * pi / 180.0) * sin(dLon / 2) * sin(dLon / 2);
    return r * 2 * atan2(sqrt(a), sqrt(1 - a));
  }
}
