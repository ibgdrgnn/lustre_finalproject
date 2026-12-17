import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../core/record_ids.dart';
import '../models/customer_profile.dart';
import 'cloudinary_service.dart';

bool customerEnabled(Map<String, dynamic> data) =>
    (data['isActive'] ?? (data['accountStatus'] != 'Disabled')) == true;

class CustomerRepository {
  CustomerRepository({FirebaseFirestore? firestore})
    : _firestore = firestore ?? FirebaseFirestore.instance;

  final FirebaseFirestore _firestore;

  Future<Map<String, dynamic>?> getProfile(String customerId) async {
    final snapshot = await _firestore
        .collection('customers')
        .doc(customerId)
        .get();
    return snapshot.data();
  }

  Stream<bool> watchAccess(String customerId) => _firestore
      .collection('customers')
      .doc(customerId)
      .snapshots(includeMetadataChanges: true)
      .where(
        (doc) => !doc.metadata.isFromCache && !doc.metadata.hasPendingWrites,
      )
      .map((doc) => doc.exists && customerEnabled(doc.data()!))
      .distinct();

  Stream<Map<String, dynamic>> watchProfile(String customerId) => _firestore
      .collection('customers')
      .doc(customerId)
      .snapshots()
      .map((snapshot) => snapshot.data() ?? <String, dynamic>{});

  Future<void> saveProfile(String customerId, CustomerProfile profile) async {
    final photo = profile.photo;
    final url = photo == null
        ? null
        : profile.photoUrl ??
              await CloudinaryService().uploadProfilePhoto(photo);
    await _firestore.collection('customers').doc(customerId).set({
      ...profile.toMap(),
      'profilePhotoUrl': url,
      'updatedAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
  }

  Stream<Set<String>> watchFavorites(String customerId) => _firestore
      .collection('customers')
      .doc(customerId)
      .snapshots()
      .map(
        (snapshot) =>
            (snapshot.data()?['favorites'] as List<dynamic>? ?? const [])
                .whereType<String>()
                .toSet(),
      );

  Future<void> toggleFavorite(
    String customerId,
    String productId,
    bool isFavorite,
  ) => _firestore.collection('customers').doc(customerId).set({
    'favorites': isFavorite
        ? FieldValue.arrayRemove([productId])
        : FieldValue.arrayUnion([productId]),
    'updatedAt': FieldValue.serverTimestamp(),
  }, SetOptions(merge: true));

  Future<String?> _findCode(String uid) async {
    // Only a server result can establish that this login needs a new profile.
    final result = await _firestore
        .collection('customers')
        .where('authUid', isEqualTo: uid)
        .where('isActive', isEqualTo: true)
        .limit(2)
        .get(const GetOptions(source: Source.server));
    if (result.docs.isEmpty) return null;
    final profile = result.docs.single;
    if (profile.id != RecordIds.profileCode(profile.data()) ||
        profile.data()['authUid'] != uid) {
      throw StateError('Customer profile mismatch.');
    }
    return profile.id;
  }

  Future<String> codeForUid(String uid) async {
    final code = await _findCode(uid);
    if (code == null) throw FirebaseAuthException(code: 'profile-unavailable');
    return code;
  }

  Future<String> ensureProfile(
    User user, {
    String? name,
    String? phoneNumber,
  }) async {
    final profiles = _firestore.collection('customers');
    var code = await _findCode(user.uid);
    if (code == null) {
      final counters = _firestore.collection('idCounters');
      final counter = counters.doc('customers');
      final guard = counters.doc('registrationGuard');
      final key = registrationKey(user.uid);
      try {
        return await _firestore.runTransaction<String>((tx) async {
          final last = (await tx.get(counter)).data()?['last'] as int?;
          if (last == null) throw StateError('Customer numbering unavailable.');
          final next = RecordIds.customer(last + 1);
          tx.update(counter, {'last': last + 1});
          tx.update(guard, {key: true});
          tx.set(profiles.doc(next), {
            'customerCode': next,
            'authUid': user.uid,
            'isActive': true,
            'displayName': name ?? user.displayName ?? '',
            'email': user.email ?? '',
            'phoneNumber': ?phoneNumber,
            'updatedAt': FieldValue.serverTimestamp(),
            'rewardPoints': 0,
            'createdAt': FieldValue.serverTimestamp(),
          });
          return next;
        });
      } on FirebaseException catch (error) {
        if (error.code != 'permission-denied') rethrow;
        // A simultaneous sign-in can win registration while this device is
        // waiting for the counter. Use only the verified winner's profile.
        code = await _findCode(user.uid);
        if (code == null) rethrow;
      }
    }
    if (name != null || phoneNumber != null) {
      await profiles.doc(code).update({
        'displayName': ?name,
        'phoneNumber': ?phoneNumber,
        'updatedAt': FieldValue.serverTimestamp(),
      });
    }
    return code;
  }
}

/// A private one-time registration flag. No customer code is stored here.
String registrationKey(String uid) => 'u${sha256.convert(utf8.encode(uid))}';
