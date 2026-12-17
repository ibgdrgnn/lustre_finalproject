import 'dart:typed_data';

import 'package:cloud_firestore/cloud_firestore.dart';

import '../core/record_ids.dart';

import '../models/bottle_record.dart';
import '../models/audit_entry.dart';
import 'audit_writer.dart';

import '../models/customer_profile.dart';
import '../models/refill_order.dart';
import 'gcash_proof_service.dart';
import 'cloudinary_service.dart';

class OrderRepository {
  OrderRepository({FirebaseFirestore? firestore})
    : _firestore = firestore ?? FirebaseFirestore.instance;

  final FirebaseFirestore _firestore;

  CollectionReference<Map<String, dynamic>> _orders(String customerId) =>
      _firestore.collection('customers').doc(customerId).collection('orders');

  Stream<List<RefillOrder>> watchOrders(String customerId) =>
      _orders(customerId)
          .orderBy('createdAt', descending: true)
          .snapshots(includeMetadataChanges: true)
          .where((snapshot) => !snapshot.metadata.isFromCache)
          .map(
            (snapshot) => snapshot.docs.map(RefillOrder.fromSnapshot).toList(),
          );

  Stream<List<BottleRecord>> watchBottleRecords(String customerId) => _firestore
      .collection('customers')
      .doc(customerId)
      .collection('bottleRecords')
      .snapshots(includeMetadataChanges: true)
      .where((snapshot) => !snapshot.metadata.isFromCache)
      .map(
        (snapshot) => snapshot.docs
            .where((doc) => doc.data()['status'] != 'Voided')
            .map((doc) => BottleRecord.fromMap(doc.id, doc.data()))
            .toList(),
      );

  Future<RefillOrder> placeOrder(
    String customerId,
    RefillOrder order, {
    Uint8List? gcashProof,
    AddressPreference? addressPreference,
  }) async {
    if (order.lines.isEmpty ||
        order.lines.any(
          (line) =>
              line.quantity <= 0 ||
              !line.unitPrice.isFinite ||
              line.unitPrice <= 0,
        ) ||
        !order.subtotal.isFinite ||
        order.subtotal <= 0 ||
        !order.discount.isFinite ||
        order.discount < 0 ||
        order.discount > order.subtotal ||
        !order.total.isFinite ||
        order.deliveryFee < 0 ||
        order.deposit < 0 ||
        order.pointsRedeemed < 0 ||
        !const ['Pickup', 'Delivery'].contains(order.method) ||
        order.schedule.trim().isEmpty ||
        (order.method == 'Delivery' && order.address.trim().isEmpty) ||
        (order.payment != 'GCash' &&
            order.payment != 'Cash on ${order.method.toLowerCase()}')) {
      throw const FormatException('Invalid order details.');
    }
    final customer = _firestore.collection('customers').doc(customerId);
    final counter = _firestore.collection('idCounters').doc('checkout');
    final bottles = customer.collection('bottleRecords');
    final isGCash = order.payment == 'GCash';
    final Map<String, dynamic>? proof;
    if (isGCash) {
      if (gcashProof == null || gcashProof.isEmpty) {
        throw ArgumentError('A GCash payment screenshot is required.');
      }
      // Firestore may retry a transaction. Upload the receipt only once.
      proof = {
        'imageUrl': await CloudinaryService().uploadPhoto(
          gcashProof,
          folder: 'gcash_receipts',
        ),
        'image': Blob(gcashProof),
        'createdAt': FieldValue.serverTimestamp(),
      };
    } else {
      proof = null;
    }
    final due = DateTime.now()
        .add(const Duration(days: 14))
        .toIso8601String()
        .substring(0, 10);
    return _firestore.runTransaction<RefillOrder>((tx) async {
      final profile = (await tx.get(customer)).data();
      if (profile == null) throw StateError('Customer profile unavailable.');
      final numbers = (await tx.get(counter)).data();
      if (numbers == null) throw StateError('Checkout numbering unavailable.');
      final orderIndex = (numbers['orders'] as int) + 1;
      var bottleIndex = numbers['bottles'] as int;
      final customerCode = RecordIds.profileCode(profile);
      if (customerCode != customerId)
        throw StateError('Customer profile mismatch.');
      final doc = _orders(customerId).doc(RecordIds.newOrder(orderIndex));
      if (proof != null) {
        tx.set(gcashProofRef(doc), {...proof, 'orderNumber': doc.id});
      }
      tx.set(doc, {
        ...order.toMap(),
        'orderNumber': doc.id,
        'customerCode': customerCode,
        if (isGCash) 'hasGCashProof': true,
        if (isGCash) 'orderTotal': order.total,
        if (isGCash) 'paymentStatus': 'Pending review',
        'createdAt': FieldValue.serverTimestamp(),
      });
      tx.update(customer, {
        'customerCode': customerCode,
        'rewardPoints': FieldValue.increment(
          order.subtotal.floor() - order.pointsRedeemed,
        ),
        'ordersPlaced': FieldValue.increment(1),
        if (order.method == 'Delivery' &&
            addressPreference != null &&
            order.address.trim().isNotEmpty) ...{
          'address': order.address.trim(),
          'addressDetails': addressPreference.details,
          'isPrimaryAddress': addressPreference.primary,
        },
        'updatedAt': FieldValue.serverTimestamp(),
      });
      for (final line in order.lines.where((line) => line.borrowBottle)) {
        for (var i = 0; i < line.quantity; i++) {
          final bottle = bottles.doc(RecordIds.newBottle(++bottleIndex));
          tx.set(bottle, {
            'orderId': doc.id,
            'orderNumber': doc.id,
            'customerCode': customerCode,
            'bottleCode': bottle.id,
            'sequence': bottleIndex,
            'productId': line.product.id,
            'productName': line.product.name,
            'size': line.size,
            'deposit': 50,
            'status': 'Borrowed',
            'borrowedAt': FieldValue.serverTimestamp(),
            'returnDue': due,
          });
        }
      }
      tx.update(counter, {
        'orders': orderIndex,
        'bottles': bottleIndex,
        'customerCode': customerCode,
      });
      return order.savedAt(doc);
    });
  }

  static Future<void> cancel(
    DocumentReference<Map<String, dynamic>> order,
    String reason,
  ) async {
    final note = reason.trim();
    if (note.isEmpty || note.length > 250)
      throw const FormatException('Enter a reason of up to 250 characters.');
    final customer = order.parent.parent!;
    final bottles = await customer
        .collection('bottleRecords')
        .where('orderId', isEqualTo: order.id)
        .get(const GetOptions(source: Source.server));
    await order.firestore.runTransaction((tx) async {
      final record = (await tx.get(order)).data();
      if (record == null || record['status'] != 'Placed') {
        throw StateError('Only a placed order can be cancelled.');
      }
      final points =
          (record['pointsRedeemed'] as num? ?? 0).toInt() -
          (record['subtotal'] as num? ?? 0).floor();
      tx.update(order, {
        'status': 'Cancelled',
        'cancellationReason': note,
        'cancelledAt': FieldValue.serverTimestamp(),
        if (record['paymentMethod'] == 'GCash')
          'refundStatus': 'Pending review',
      });
      tx.update(customer, {
        'rewardPoints': FieldValue.increment(points),
        'ordersPlaced': FieldValue.increment(-1),
      });
      for (final bottle in bottles.docs) {
        tx.update(bottle.reference, {'status': 'Voided'});
      }
    });
  }

  static Future<void> resolveRefund(
    DocumentReference<Map<String, dynamic>> order, {
    required bool paid,
    required String evidence,
  }) async {
    final note = evidence.trim();
    if (note.isEmpty || note.length > 250)
      throw const FormatException('Enter a valid reference or explanation.');
    await order.firestore.runTransaction((tx) async {
      final doc = await tx.get(order);
      final data = doc.data();
      if (data == null ||
          data['status'] != 'Cancelled' ||
          data['paymentMethod'] != 'GCash' ||
          data['refundStatus'] != 'Pending review') {
        throw StateError('This refund is no longer awaiting review.');
      }
      await writeAdminChange(tx, order, AuditArea.refunds, data, {
        'refundStatus': paid ? 'Refunded' : 'No payment received',
        'refundNote': note,
        'refundAmount': paid ? RefillOrder.fromSnapshot(doc).total : 0,
        'refundReviewedAt': FieldValue.serverTimestamp(),
      });
    });
  }
}
