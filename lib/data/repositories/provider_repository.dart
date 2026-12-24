import 'package:cloud_firestore/cloud_firestore.dart';
import '../../core/utils/geohash.dart';

class ProviderItem {
  final String id;
  final String name;
  final String service;
  final String bio;
  final String city;
  final bool available;
  final bool verified;
  final double ratingSum;
  final int ratingCount;
  final GeoPoint location;
  final String geohash;
  /// null when the customer's location is unknown.
  final double? distanceKm;

  const ProviderItem({
    required this.id,
    required this.name,
    required this.service,
    required this.bio,
    required this.city,
    required this.available,
    required this.verified,
    required this.ratingSum,
    required this.ratingCount,
    required this.location,
    required this.geohash,
    required this.distanceKm,
  });

  double get rating => ratingCount == 0 ? 0.0 : ratingSum / ratingCount;

  factory ProviderItem.fromDoc(
    DocumentSnapshot<Map<String, dynamic>> doc, {
    double? userLat,
    double? userLon,
  }) {
    final data = doc.data() ?? {};
    final loc = (data['location'] as GeoPoint?) ?? const GeoPoint(0, 0);
    final double? dist = (userLat == null || userLon == null)
        ? null
        : GeoHash.distanceKm(userLat, userLon, loc.latitude, loc.longitude);
    return ProviderItem(
      id: doc.id,
      name: (data['name'] ?? '') as String,
      service: (data['service'] ?? '') as String,
      bio: (data['bio'] ?? '') as String,
      city: (data['city'] ?? '') as String,
      available: (data['available'] ?? false) as bool,
      verified: (data['verified'] ?? false) as bool,
      ratingSum: ((data['ratingSum'] ?? 0) as num).toDouble(),
      ratingCount: ((data['ratingCount'] ?? 0) as num).toInt(),
      location: loc,
      geohash: (data['geohash'] ?? '') as String,
      distanceKm: dist,
    );
  }
}

class ProviderRepository {
  final FirebaseFirestore _db;

  ProviderRepository({FirebaseFirestore? db}) : _db = db ?? FirebaseFirestore.instance;

  /// Returns verified providers for a service.
  /// With a known location: filtered by radius and sorted by distance.
  /// Without a location: returns providers without distance, sorted by rating.
  Future<List<ProviderItem>> nearby({
    required String serviceId,
    double? userLat,
    double? userLon,
    double radiusKm = 25.0,
    bool onlyAvailable = false,
  }) async {
    final hasLocation = userLat != null && userLon != null;
    final Map<String, ProviderItem> results = {};

    if (!hasLocation) {
      Query<Map<String, dynamic>> query = _db
          .collection('providers')
          .where('service', isEqualTo: serviceId)
          .where('verified', isEqualTo: true)
          .where('searchable', isEqualTo: true)
          .limit(50);
      if (onlyAvailable) {
        query = query.where('available', isEqualTo: true);
      }
      final snap = await query.get();
      for (final doc in snap.docs) {
        final item = ProviderItem.fromDoc(doc);
        results[item.id] = item;
      }
      final list = results.values.toList()
        ..sort((a, b) => b.rating.compareTo(a.rating));
      return list;
    }

    final prefixes = GeoHash.queryPrefixes(userLat, userLon, radiusKm);
    for (final prefix in prefixes) {
      Query<Map<String, dynamic>> query = _db
          .collection('providers')
          .where('service', isEqualTo: serviceId)
          .where('verified', isEqualTo: true)
          .where('searchable', isEqualTo: true)
          .where('geohash', isGreaterThanOrEqualTo: prefix)
          .where('geohash', isLessThan: '$prefix\uf8ff')
          .limit(50);

      if (onlyAvailable) {
        query = query.where('available', isEqualTo: true);
      }

      final snap = await query.get();
      for (final doc in snap.docs) {
        final item = ProviderItem.fromDoc(doc, userLat: userLat, userLon: userLon);
        if ((item.distanceKm ?? double.infinity) <= radiusKm) {
          results[item.id] = item;
        }
      }
    }

    final list = results.values.toList()
      ..sort((a, b) => (a.distanceKm ?? 0).compareTo(b.distanceKm ?? 0));
    return list;
  }

  /// Finds the closest verified providers across every service category.
  /// Provider coordinates must be stored as GeoPoint and geohash by the
  /// provider profile workflow. Results are deduplicated across geohash cells.
  Future<List<ProviderItem>> nearestAcrossServices({
    required double userLat,
    required double userLon,
    double radiusKm = 30,
    int limit = 8,
    bool onlyAvailable = false,
  }) async {
    final results = <String, ProviderItem>{};
    final prefixes = GeoHash.queryPrefixes(userLat, userLon, radiusKm);

    for (final prefix in prefixes) {
      Query<Map<String, dynamic>> query = _db
          .collection('providers')
          .where('verified', isEqualTo: true)
          .where('searchable', isEqualTo: true)
          .where('geohash', isGreaterThanOrEqualTo: prefix)
          .where('geohash', isLessThan: '$prefix\uf8ff')
          .limit(50);
      if (onlyAvailable) {
        query = query.where('available', isEqualTo: true);
      }
      final snapshot = await query.get();
      for (final doc in snapshot.docs) {
        final item = ProviderItem.fromDoc(doc, userLat: userLat, userLon: userLon);
        // Ignore missing/placeholder coordinates (0,0) and malformed profiles.
        if (item.location.latitude == 0 && item.location.longitude == 0) continue;
        if (item.distanceKm != null && item.distanceKm! <= radiusKm) {
          results[item.id] = item;
        }
      }
    }

    final sorted = results.values.toList()
      ..sort((a, b) {
        final distance = (a.distanceKm ?? double.infinity)
            .compareTo(b.distanceKm ?? double.infinity);
        if (distance != 0) return distance;
        return b.rating.compareTo(a.rating);
      });
    return sorted.take(limit).toList();
  }

  Stream<bool> watchAvailability(String providerId) {
    return _db.collection('providers').doc(providerId).snapshots().map(
          (doc) => (doc.data()?['available'] ?? false) as bool,
        );
  }

  Future<void> setAvailability(String providerId, bool available) {
    return _db.collection('providers').doc(providerId).update({
      'available': available,
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }
}
