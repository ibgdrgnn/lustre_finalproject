import 'package:cloud_firestore/cloud_firestore.dart';

class SubscriptionRepository {
  SubscriptionRepository({FirebaseFirestore? firestore})
    : _firestore = firestore ?? FirebaseFirestore.instance;

  final FirebaseFirestore _firestore;

  DocumentReference<Map<String, dynamic>> _plan(String customerId) => _firestore
      .collection('customers')
      .doc(customerId)
      .collection('subscriptions')
      .doc('current');

  Stream<String?> watchPlan(String customerId) =>
      _plan(customerId)
          .snapshots(includeMetadataChanges: true)
          .where((snapshot) => !snapshot.metadata.isFromCache)
          .map((snapshot) => snapshot.data()?['planName'] as String?);

  Future<void> choosePlan(String customerId, String planName) =>
      _plan(customerId).set({
        'planName': planName,
        'status': 'Selected',
        'updatedAt': FieldValue.serverTimestamp(),
      });

  Future<void> clearPlan(String customerId) => _plan(customerId).set({
    'planName': null,
    'status': 'Cancelled',
    'updatedAt': FieldValue.serverTimestamp(),
  });
}
