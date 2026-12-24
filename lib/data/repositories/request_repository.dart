import 'package:cloud_firestore/cloud_firestore.dart';
import '../models/service_request.dart';

/// Last known live position of a provider who is on the way.
class ProviderLocation {
  final double lat;
  final double lng;
  final double? heading;
  final DateTime? updatedAt;

  const ProviderLocation({
    required this.lat,
    required this.lng,
    this.heading,
    this.updatedAt,
  });

  /// True when the position has not been refreshed for a while.
  bool get isStale =>
      updatedAt == null || DateTime.now().difference(updatedAt!) > const Duration(minutes: 2);
}

class RequestRepository {
  final FirebaseFirestore _db;

  RequestRepository({FirebaseFirestore? db}) : _db = db ?? FirebaseFirestore.instance;

  Future<String> createRequest({
    required String customerId,
    required String customerName,
    required String customerPhone,
    required String providerId,
    required String providerName,
    required String serviceId,
    required String when,
    required String description,
    required String address,
    double? lat,
    double? lng,
  }) async {
    final reqRef = _db.collection('requests').doc();
    final phoneRef = reqRef.collection('shared').doc('customerPhone');
    final batch = _db.batch();

    batch.set(reqRef, {
      'customerId': customerId,
      'customerName': customerName,
      'providerId': providerId,
      'providerName': providerName,
      'serviceId': serviceId,
      'when': when,
      'description': description,
      'status': RequestStatus.newReq.value,
      'expiresAt': Timestamp.fromDate(DateTime.now().add(const Duration(minutes: 15))),
      'createdAt': FieldValue.serverTimestamp(),
      'updatedAt': FieldValue.serverTimestamp(),
    });

    batch.set(phoneRef, {'phone': customerPhone});
    batch.set(reqRef.collection('shared').doc('customerAddress'), {
      'address': address.trim(),
      if (lat != null && lng != null) ...{'lat': lat, 'lng': lng},
    });
    await batch.commit();
    return reqRef.id;
  }

  Future<ServiceRequest?> getRequestById(String requestId) async {
    final snap = await _db.collection('requests').doc(requestId).get();
    if (!snap.exists) return null;
    return ServiceRequest.fromDoc(snap);
  }

  Future<void> acceptRequest({
    required String requestId,
    required String providerPhone,
  }) async {
    final reqRef = _db.collection('requests').doc(requestId);
    final phoneRef = reqRef.collection('shared').doc('providerPhone');
    final batch = _db.batch();

    batch.update(reqRef, {
      'status': RequestStatus.accepted.value,
      'updatedAt': FieldValue.serverTimestamp(),
    });
    batch.set(phoneRef, {'phone': providerPhone});
    await batch.commit();
  }

  Future<void> updateStatus(String requestId, RequestStatus nextStatus) {
    return _db.collection('requests').doc(requestId).update({
      'status': nextStatus.value,
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }

  Future<void> rateRequest({
    required String requestId,
    required int rating,
    String? review,
  }) {
    final data = <String, dynamic>{
      'rating': rating.clamp(1, 5),
      'ratedAt': FieldValue.serverTimestamp(),
    };
    if (review != null && review.trim().isNotEmpty) {
      data['review'] = review.trim();
    }
    return _db.collection('requests').doc(requestId).update(data);
  }

  /// Readable by the provider only after accepting (enforced by rules).
  Future<Map<String, dynamic>?> fetchAddress(String requestId) async {
    try {
      final snap = await _db.collection('requests').doc(requestId).collection('shared').doc('customerAddress').get();
      return snap.data();
    } catch (_) {
      return null;
    }
  }

  Future<String?> fetchSharedPhone(String requestId, {required bool isProviderPhone}) async {
    try {
      final docId = isProviderPhone ? 'providerPhone' : 'customerPhone';
      final snap = await _db
          .collection('requests')
          .doc(requestId)
          .collection('shared')
          .doc(docId)
          .get();
      return snap.data()?['phone'] as String?;
    } catch (_) {
      return null;
    }
  }

  /// Live updates of a single request (status changes while a map is open).
  Stream<ServiceRequest?> watchRequest(String requestId) {
    return _db.collection('requests').doc(requestId).snapshots().map(
          (s) => s.exists ? ServiceRequest.fromDoc(s) : null,
        );
  }

  /// Live position of the provider (readable by both parties while on the way).
  Stream<ProviderLocation?> watchProviderLocation(String requestId) {
    return _db
        .collection('requests')
        .doc(requestId)
        .collection('tracking')
        .doc('provider')
        .snapshots()
        .map((s) {
      final d = s.data();
      if (d == null) return null;
      final lat = (d['lat'] as num?)?.toDouble();
      final lng = (d['lng'] as num?)?.toDouble();
      if (lat == null || lng == null) return null;
      return ProviderLocation(
        lat: lat,
        lng: lng,
        heading: (d['heading'] as num?)?.toDouble(),
        updatedAt: (d['updatedAt'] as Timestamp?)?.toDate(),
      );
    });
  }

  /// Provider only; rules allow it while the request is `on_the_way`.
  Future<void> publishProviderLocation({
    required String requestId,
    required double lat,
    required double lng,
    double? heading,
  }) {
    return _db
        .collection('requests')
        .doc(requestId)
        .collection('tracking')
        .doc('provider')
        .set({
      'lat': lat,
      'lng': lng,
      if (heading != null && heading >= 0 && heading <= 360) 'heading': heading,
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }

  Future<void> clearProviderLocation(String requestId) async {
    try {
      await _db
          .collection('requests')
          .doc(requestId)
          .collection('tracking')
          .doc('provider')
          .delete();
    } catch (_) {
      // Best effort: the document may not exist.
    }
  }

  Stream<List<ServiceRequest>> watchCustomerRequests(String customerId) {
    return _db
        .collection('requests')
        .where('customerId', isEqualTo: customerId)
        .orderBy('createdAt', descending: true)
        .snapshots()
        .map((s) => s.docs.map(ServiceRequest.fromDoc).toList());
  }

  Stream<List<ServiceRequest>> watchProviderInbox(String providerId) {
    return _db
        .collection('requests')
        .where('providerId', isEqualTo: providerId)
        .orderBy('createdAt', descending: true)
        .snapshots()
        .map((s) => s.docs.map(ServiceRequest.fromDoc).toList());
  }

  Stream<QuerySnapshot<Map<String, dynamic>>> watchMessages(String requestId) {
    return _db
        .collection('requests')
        .doc(requestId)
        .collection('messages')
        .orderBy('createdAt', descending: false)
        .snapshots();
  }

  Future<void> sendMessage({
    required String requestId,
    required String senderId,
    required String text,
  }) {
    return _db.collection('requests').doc(requestId).collection('messages').add({
      'senderId': senderId,
      'text': text.trim(),
      'createdAt': FieldValue.serverTimestamp(),
    });
  }

  Future<void> submitReport({
    required String reporterId,
    required String targetId,
    required String requestId,
    required String reason,
  }) {
    return _db.collection('reports').add({
      'reporterId': reporterId,
      'targetId': targetId,
      'requestId': requestId,
      'reason': reason.trim(),
      'status': 'open',
      'createdAt': FieldValue.serverTimestamp(),
    });
  }
}
