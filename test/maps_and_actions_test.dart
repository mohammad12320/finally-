import 'package:anjezli_app/data/models/service_request.dart';
import 'package:anjezli_app/data/repositories/request_repository.dart';
import 'package:anjezli_app/features/maps/map_utils.dart';
import 'package:anjezli_app/features/requests/request_actions.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';

void main() {
  group('map helpers', () {
    test('isValidPoint rejects unset and out-of-range coordinates', () {
      expect(isValidPoint(25.2, 55.27), isTrue);
      expect(isValidPoint(0, 0), isFalse);
      expect(isValidPoint(91, 10), isFalse);
      expect(isValidPoint(10, 181), isFalse);
      expect(isValidPoint(double.nan, 10), isFalse);
    });

    test('boundsOf covers all points and is null when empty', () {
      expect(boundsOf(const <LatLng>[]), isNull);
      final b = boundsOf(
          const [LatLng(25.0, 55.0), LatLng(25.5, 55.4), LatLng(24.9, 55.2)]);
      expect(b, isNotNull);
      expect(b!.south, 24.9);
      expect(b.west, 55.0);
      expect(b.north, 25.5);
      expect(b.east, 55.4);
    });
  });

  group('live tracking', () {
    test('provider location is stale when old or without timestamp', () {
      expect(const ProviderLocation(lat: 1, lng: 1).isStale, isTrue);
      expect(
        ProviderLocation(lat: 1, lng: 1, updatedAt: DateTime.now()).isStale,
        isFalse,
      );
      expect(
        ProviderLocation(
          lat: 1,
          lng: 1,
          updatedAt: DateTime.now().subtract(const Duration(minutes: 5)),
        ).isStale,
        isTrue,
      );
    });

    test(
        'provider workflow goes accepted -> on the way -> arrived -> completed',
        () {
      expect(RequestActions.nextStep(RequestStatus.accepted)?.next,
          RequestStatus.onTheWay);
      expect(RequestActions.nextStep(RequestStatus.onTheWay)?.next,
          RequestStatus.arrived);
      expect(RequestActions.nextStep(RequestStatus.arrived)?.next,
          RequestStatus.completed);
      expect(RequestActions.nextStep(RequestStatus.newReq), isNull);
      expect(RequestActions.nextStep(RequestStatus.completed), isNull);
      expect(RequestActions.nextStep(RequestStatus.cancelled), isNull);
    });
  });
}
