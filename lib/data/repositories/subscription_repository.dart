import 'dart:io';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_storage/firebase_storage.dart';

class SubscriptionPlan {
  final double price;
  final String currency;
  final String paymentInstructions;
  final bool active;
  const SubscriptionPlan({
    required this.price,
    required this.currency,
    required this.paymentInstructions,
    required this.active,
  });

  factory SubscriptionPlan.fromMap(Map<String, dynamic> m) => SubscriptionPlan(
        price: ((m['price'] ?? 0) as num).toDouble(),
        currency: (m['currency'] ?? 'JOD') as String,
        paymentInstructions: (m['paymentInstructions'] ?? '') as String,
        active: m['active'] == true && ((m['price'] ?? 0) as num) > 0,
      );
}

class PaymentRecord {
  final String id;
  final String status; // pending_review | paid | rejected
  final double amount;
  final String currency;
  final String reference;
  final String reviewNote;
  final DateTime? createdAt;
  const PaymentRecord({
    required this.id,
    required this.status,
    required this.amount,
    required this.currency,
    required this.reference,
    required this.reviewNote,
    required this.createdAt,
  });

  factory PaymentRecord.fromDoc(QueryDocumentSnapshot<Map<String, dynamic>> d) {
    final m = d.data();
    return PaymentRecord(
      id: d.id,
      status: (m['status'] ?? '') as String,
      amount: ((m['amount'] ?? 0) as num).toDouble(),
      currency: (m['currency'] ?? '') as String,
      reference: (m['paymentReference'] ?? '') as String,
      reviewNote: (m['reviewNote'] ?? '') as String,
      createdAt: (m['createdAt'] as Timestamp?)?.toDate(),
    );
  }
}

class SubscriptionRepository {
  SubscriptionRepository({
    FirebaseFirestore? db,
    FirebaseStorage? storage,
    FirebaseFunctions? functions,
  })  : _db = db ?? FirebaseFirestore.instance,
        _storage = storage ?? FirebaseStorage.instance,
        _functions = functions ?? FirebaseFunctions.instanceFor(region: 'europe-west1');

  final FirebaseFirestore _db;
  final FirebaseStorage _storage;
  final FirebaseFunctions _functions;

  String get _uid => FirebaseAuth.instance.currentUser!.uid;

  Stream<SubscriptionPlan?> watchPlan() => _db
      .collection('subscriptionPlans')
      .doc('monthly')
      .snapshots()
      .map((d) => d.exists ? SubscriptionPlan.fromMap(d.data()!) : null);

  Stream<Map<String, dynamic>?> watchProvider() =>
      _db.collection('providers').doc(_uid).snapshots().map((d) => d.data());

  Stream<List<PaymentRecord>> watchPayments() => _db
      .collection('payments')
      .where('providerId', isEqualTo: _uid)
      .orderBy('createdAt', descending: true)
      .limit(20)
      .snapshots()
      .map((s) => s.docs.map(PaymentRecord.fromDoc).toList());

  /// Uploads the receipt privately, then asks the server to record the payment.
  /// Only the storage PATH is sent (never a public download URL).
  Future<void> submitPayment({
    required File proof,
    required String contentType,
    required String reference,
  }) async {
    final ext = contentType == 'image/png'
        ? 'png'
        : contentType == 'image/webp'
            ? 'webp'
            : 'jpg';
    final path = 'paymentProofs/$_uid/${DateTime.now().millisecondsSinceEpoch}.$ext';
    await _storage.ref(path).putFile(proof, SettableMetadata(contentType: contentType));
    await _functions.httpsCallable('submitSubscriptionPayment').call({
      'paymentReference': reference,
      'proofPath': path,
    });
  }
}
