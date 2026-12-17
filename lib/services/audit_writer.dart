import 'package:cloud_firestore/cloud_firestore.dart';

import 'package:firebase_auth/firebase_auth.dart';

import '../core/record_ids.dart';

import '../models/audit_entry.dart';

const auditCollection = 'auditLogs';

Map<String, dynamic> auditData(String targetId, AuditChange change) {
  final user = FirebaseAuth.instance.currentUser;
  if (user == null) throw StateError('Sign in to save admin changes.');
  return {
    'actorId': user.uid,
    'actorEmail': user.email ?? '',
    'area': change.area.name,
    'action': change.action,
    'subject': change.subject,
    'detail': change.detail,
    'targetId': targetId,
    'createdAt': FieldValue.serverTimestamp(),
  };
}

/// Read only after any other transaction reads. A retry re-allocates from
/// the current numbers, and a failed write consumes neither number.
Future<({int firstProduct, String logId})> reserveAdminIds(
  Transaction tx,
  FirebaseFirestore db, {
  int products = 0,
}) async {
  final ref = db.collection('idCounters').doc('admin');
  final data = (await tx.get(ref)).data();
  if (data == null) throw StateError('Admin numbering unavailable.');
  final last = data['products'] as int;
  final log = (data['logs'] as int) + 1;
  tx.update(ref, {'products': last + products, 'logs': log});
  return (firstProduct: last + 1, logId: RecordIds.audit(log));
}

Future<void> writeAdminChange(
  Transaction tx,
  DocumentReference<Map<String, dynamic>> ref,
  AuditArea area,
  Map<String, dynamic>? before,
  Map<String, dynamic> patch, {
  bool merge = false,
}) async {
  final change = AuditChange.forUpdate(area, ref.id, before, patch);
  if (change == null) return;
  final ids = await reserveAdminIds(tx, ref.firestore);

  if (merge) {
    tx.set(ref, patch, SetOptions(merge: true));
  } else {
    tx.update(ref, patch);
  }
  tx.set(
    ref.firestore.collection(auditCollection).doc(ids.logId),
    auditData(ref.id, change),
  );
}
