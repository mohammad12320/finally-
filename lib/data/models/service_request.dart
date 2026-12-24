import 'package:cloud_firestore/cloud_firestore.dart';

enum RequestStatus {
  newReq('new'),
  accepted('accepted'),
  declined('declined'),
  onTheWay('on_the_way'),
  arrived('arrived'),
  completed('completed'),
  cancelled('cancelled'),
  expired('expired');

  final String value;
  const RequestStatus(this.value);

  static RequestStatus fromString(String? raw) {
    return RequestStatus.values.firstWhere(
      (e) => e.value == raw,
      orElse: () => RequestStatus.newReq,
    );
  }
}

class ServiceRequest {
  final String id;
  final String customerId;
  final String customerName;
  final String providerId;
  final String providerName;
  final String serviceId;
  final String when;
  final String description;
  final RequestStatus status;
  final DateTime? expiresAt;
  final DateTime? createdAt;
  final int? rating;
  final String? review;

  const ServiceRequest({
    required this.id,
    required this.customerId,
    required this.customerName,
    required this.providerId,
    required this.providerName,
    required this.serviceId,
    required this.when,
    required this.description,
    required this.status,
    this.expiresAt,
    this.createdAt,
    this.rating,
    this.review,
  });

  RequestStatus get effectiveStatus {
    if (status == RequestStatus.newReq &&
        expiresAt != null &&
        DateTime.now().isAfter(expiresAt!)) {
      return RequestStatus.expired;
    }
    return status;
  }

  bool get isLive => const {
        RequestStatus.accepted,
        RequestStatus.onTheWay,
        RequestStatus.arrived,
        RequestStatus.completed,
      }.contains(effectiveStatus);

  bool get isChatOpen => const {
        RequestStatus.accepted,
        RequestStatus.onTheWay,
        RequestStatus.arrived,
      }.contains(effectiveStatus);

  String get arabicStatusLabel {
    switch (effectiveStatus) {
      case RequestStatus.newReq:
        return 'بانتظار الرد';
      case RequestStatus.accepted:
        return 'مقبول';
      case RequestStatus.declined:
        return 'مرفوض';
      case RequestStatus.onTheWay:
        return 'في الطريق';
      case RequestStatus.arrived:
        return 'وصل للموقع';
      case RequestStatus.completed:
        return 'مكتمل';
      case RequestStatus.cancelled:
        return 'ملغي';
      case RequestStatus.expired:
        return 'منتهي المهلة';
    }
  }

  factory ServiceRequest.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final d = doc.data() ?? {};
    return ServiceRequest(
      id: doc.id,
      customerId: (d['customerId'] ?? '') as String,
      customerName: (d['customerName'] ?? '') as String,
      providerId: (d['providerId'] ?? '') as String,
      providerName: (d['providerName'] ?? '') as String,
      serviceId: (d['serviceId'] ?? '') as String,
      when: (d['when'] ?? 'now') as String,
      description: (d['description'] ?? '') as String,
      status: RequestStatus.fromString(d['status'] as String?),
      expiresAt: (d['expiresAt'] as Timestamp?)?.toDate(),
      createdAt: (d['createdAt'] as Timestamp?)?.toDate(),
      rating: (d['rating'] as num?)?.toInt(),
      review: d['review'] as String?,
    );
  }
}
