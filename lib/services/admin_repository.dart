import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/widgets.dart' show StringCharacters;

import '../core/record_ids.dart';

import '../models/product.dart';
import '../models/refill_order.dart';
import '../models/product_inventory.dart';
import '../models/audit_entry.dart';
import '../models/audit_report.dart';
import 'audit_writer.dart';

class AdminRepository {
  AdminRepository({FirebaseFirestore? firestore})
    : _db = firestore ?? FirebaseFirestore.instance;

  final FirebaseFirestore _db;

  Stream<List<QueryDocumentSnapshot<Map<String, dynamic>>>> watchCustomers() =>
      _db
          .collection('customers')
          .snapshots(includeMetadataChanges: true)
          .where((s) => !s.metadata.isFromCache)
          .map((s) => s.docs);

  Stream<Map<String, AuditCustomer>> watchCustomerNames() =>
      watchCustomers().map(_customerNames);

  Map<String, AuditCustomer> _customerNames(
    List<QueryDocumentSnapshot<Map<String, dynamic>>> docs,
  ) {
    final names = <String, AuditCustomer>{};
    for (final doc in docs) {
      final name = auditCustomerName(doc.data());
      if (name == null) continue;
      final created = doc.data()['createdAt'];
      names[doc.id] = (
        name: name,
        createdAt: created is Timestamp ? created.toDate() : null,
      );
    }
    return names;
  }

  Stream<List<QueryDocumentSnapshot<Map<String, dynamic>>>> watchProducts() =>
      _db.collection('products').snapshots().map((s) => s.docs);

  Stream<List<QueryDocumentSnapshot<Map<String, dynamic>>>> watchOrders() => _db
      .collectionGroup('orders')
      .snapshots(includeMetadataChanges: true)
      .where((s) => !s.metadata.isFromCache)
      .map((s) => s.docs);

  Stream<List<QueryDocumentSnapshot<Map<String, dynamic>>>> watchContainers() =>
      _db
          .collectionGroup('bottleRecords')
          .snapshots(includeMetadataChanges: true)
          .where((s) => !s.metadata.isFromCache)
          .map(
            (s) => s.docs.where((d) => d.data()['status'] != 'Voided').toList(),
          );

  DocumentReference<Map<String, dynamic>> get shop =>
      _db.collection('settings').doc('shop');

  Stream<DocumentSnapshot<Map<String, dynamic>>> watchShop() =>
      shop.snapshots();

  Query<Map<String, dynamic>> get _auditLog =>
      _db.collection(auditCollection).orderBy('createdAt', descending: true);

  // Only read the full history on explicit export, independent of UI pagination.
  Future<AuditReport> loadAuditReport({
    required String area,
    required String search,
  }) async {
    const server = GetOptions(source: Source.server);
    final snapshot = await _auditLog.get(server);
    final entries = snapshot.docs
        .map((doc) => AuditEntry.fromMap(doc.data(), id: doc.id))
        .toList();
    final names =
        (area == 'All' || area == AuditArea.customers.label) &&
            entries.any((e) => e.change.area == AuditArea.customers)
        ? _customerNames((await _db.collection('customers').get(server)).docs)
        : const <String, AuditCustomer>{};
    final shopName = (await shop.get(server)).data()?['name'] as String?;
    return AuditReport(
      shopName: shopName ?? 'RefillRonda Station (Matina)',
      area: area,
      search: search,
      entries: entries,
      names: names,
    );
  }

  Stream<List<AuditEntry>> watchAuditLog({required int limit}) => _auditLog
      .limit(limit)
      .snapshots(includeMetadataChanges: true)
      .where((snap) => !snap.metadata.isFromCache)
      .map(
        (snap) => snap.docs
            .map((doc) => AuditEntry.fromMap(doc.data(), id: doc.id))
            .toList(),
      );

  Future<void> _save(
    DocumentReference<Map<String, dynamic>> ref,
    AuditArea area,
    Map<String, dynamic> data,
  ) => _db.runTransaction<void>((tx) async {
    final before = (await tx.get(ref)).data();
    if (area == AuditArea.products && before == null)
      throw StateError('Refresh the product list.');
    await writeAdminChange(tx, ref, area, before, {
      ...data,
      'updatedAt': FieldValue.serverTimestamp(),
    }, merge: true);
  });

  Future<void> saveShop(Map<String, dynamic> data) =>
      _save(shop, AuditArea.settings, data);

  Future<void> saveProduct(String? id, Map<String, dynamic> data) {
    if (id == null || id.isEmpty) return _createProducts([data]);
    return _save(_db.collection('products').doc(id), AuditArea.products, data);
  }

  Future<void> setProductArchived(
    InventoryItem item, {
    required bool archived,
  }) {
    final ref = _db.collection('products').doc(item.id);
    return _db.runTransaction<void>((tx) async {
      final before = (await tx.get(ref)).data();
      if (before == null) throw StateError('Refresh the product list.');
      if ((before['isActive'] == false) == archived) return;
      await writeAdminChange(tx, ref, AuditArea.products, before, {
        'isActive': !archived,
        'archivedAt': archived
            ? FieldValue.serverTimestamp()
            : FieldValue.delete(),
        'updatedAt': FieldValue.serverTimestamp(),
      }, merge: true);
    });
  }

  Future<void> seedDefaultProducts() => _createProducts([
    for (final p in expandProductVarieties(products))
      {...p.toMap(), 'catalogKey': p.id},
  ], seed: true);

  Future<void> _createProducts(
    List<Map<String, dynamic>> rows, {
    bool seed = false,
  }) => _db.runTransaction<void>((tx) async {
    final ids = await reserveAdminIds(tx, _db, products: rows.length);
    if (seed && ids.firstProduct != 1) {
      throw StateError('Products have already been loaded.');
    }
    final catalog = _db.collection('products');
    for (final (index, row) in rows.indexed) {
      final sequence = ids.firstProduct + index;
      tx.set(catalog.doc(RecordIds.product(sequence)), {
        ...row,
        'sequence': sequence,
        'updatedAt': FieldValue.serverTimestamp(),
      });
    }
    final target = seed
        ? 'default-products'
        : RecordIds.product(ids.firstProduct);
    final change = seed
        ? AuditChange(
            AuditArea.products,
            'Default products loaded',
            'Product catalog',
            '${rows.length} default products saved',
          )
        : AuditChange.forUpdate(AuditArea.products, target, null, rows.single)!;
    tx.set(
      _db.collection(auditCollection).doc(ids.logId),
      auditData(target, change),
    );
  });

  Future<void> updateOrder(
    DocumentReference<Map<String, dynamic>> ref,
    String status, {
    String? cancellationReason,
  }) => _db.runTransaction<void>((tx) async {
    final reason = cancellationReason?.trim() ?? '';
    if (status == 'Cancelled' &&
        (reason.isEmpty || reason.characters.length > 250)) {
      throw const FormatException(
        'Enter a cancellation reason of up to 250 characters.',
      );
    }
    final data = (await tx.get(ref)).data();
    if (data == null || data['status'] == 'Cancelled')
      throw StateError('This order can no longer be changed.');
    if (data['status'] == status) return;
    final method = data['fulfillmentMethod'] as String? ?? 'Pickup';
    if (!RefillOrder.statusesFor(method).contains(status)) {
      throw StateError('Invalid order status for $method.');
    }
    await writeAdminChange(tx, ref, AuditArea.orders, data, {
      'status': status,
      'updatedAt': FieldValue.serverTimestamp(),
      if (status == 'Cancelled') ...{
        'cancellationReason': reason,
        'cancelledBy': 'admin',
        'cancelledAt': FieldValue.serverTimestamp(),
        if (data['paymentMethod'] == 'GCash') 'refundStatus': 'Pending review',
      },
    });
  });

  Future<void> updateContainer(
    DocumentReference<Map<String, dynamic>> ref,
    String status,
  ) => _db.runTransaction<void>((tx) async {
    final data = (await tx.get(ref)).data();
    if (data == null || data['status'] == 'Voided')
      throw StateError('This bottle has been voided.');
    if (data['status'] == status) return;
    await writeAdminChange(tx, ref, AuditArea.bottles, data, {
      'status': status,
      'returnedAt': status == 'Returned' ? FieldValue.serverTimestamp() : null,
    });
  });

  Future<void> updateCustomer(String id, Map<String, dynamic> data) =>
      _save(_db.collection('customers').doc(id), AuditArea.customers, data);
}
