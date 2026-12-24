import 'package:flutter_test/flutter_test.dart';
import 'package:anjezli_app/core/utils/geohash.dart';
import 'package:anjezli_app/data/models/service_request.dart';

void main() {
  test('GeoHash encode and distance calculation are consistent', () {
    final hash = GeoHash.encode(32.5568, 35.8469, precision: 9);
    expect(hash.length, 9);

    final dist = GeoHash.distanceKm(32.5568, 35.8469, 32.5568, 35.8469);
    expect(dist, closeTo(0.0, 0.001));

    final prefixes = GeoHash.queryPrefixes(32.5568, 35.8469, 25.0);
    expect(prefixes, isNotEmpty);
  });

  test('ServiceRequest effectiveStatus detects expiry on new requests', () {
    final req = ServiceRequest(
      id: 'r1',
      customerId: 'c1',
      customerName: 'محمد',
      providerId: 'p1',
      providerName: 'أبو خالد',
      serviceId: 'plumber',
      when: 'now',
      description: 'تسرب مياه',
      status: RequestStatus.newReq,
      expiresAt: DateTime.now().subtract(const Duration(minutes: 1)),
    );

    expect(req.effectiveStatus, RequestStatus.expired);
    expect(req.isLive, isFalse);
    expect(req.isChatOpen, isFalse);
  });

  test('ServiceRequest opens chat and phone sharing when accepted', () {
    final req = ServiceRequest(
      id: 'r2',
      customerId: 'c1',
      customerName: 'محمد',
      providerId: 'p1',
      providerName: 'أبو خالد',
      serviceId: 'plumber',
      when: 'now',
      description: 'تسرب مياه',
      status: RequestStatus.accepted,
    );

    expect(req.isLive, isTrue);
    expect(req.isChatOpen, isTrue);
  });
}
