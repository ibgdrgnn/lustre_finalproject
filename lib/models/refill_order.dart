import 'package:cloud_firestore/cloud_firestore.dart';

import '../core/record_ids.dart';

import 'cart_line.dart';

class RefillOrder {
  const RefillOrder({
    required this.id,
    required this.lines,
    required this.subtotal,
    required this.deposit,
    required this.deliveryFee,
    required this.method,
    required this.schedule,
    required this.payment,
    this.reference,
    this.paymentStatus = '',
    this.hasGCashProof = false,
    this.address = '',
    this.status = 'Placed',
    this.cancellationReason = '',
    this.cancelledByShop = false,
    this.discount = 0,
    this.pointsRedeemed = 0,
    this.createdAt,
  });
  final String id;
  final DocumentReference<Map<String, dynamic>>? reference;
  final String paymentStatus;
  final bool hasGCashProof;
  final List<CartLine> lines;
  final double subtotal;
  final int deposit;
  final double deliveryFee;
  final String method;
  final String schedule;
  final String payment;
  final String address;
  final String status;
  final String cancellationReason;
  final bool cancelledByShop;
  final double discount;
  final int pointsRedeemed;
  final DateTime? createdAt;
  double get total =>
      (subtotal - discount).clamp(0, double.infinity) + deposit + deliveryFee;

  static const _commonStatuses = ['Placed', 'Confirmed', 'Preparing'];
  static const _pickupStatuses = ['Ready for pickup', 'Picked up'];
  static const _deliveryStatuses = ['Out for delivery', 'Delivered'];
  static const allStatuses = [
    ..._commonStatuses,
    ..._pickupStatuses,
    ..._deliveryStatuses,
    'Cancelled',
  ];

  static List<String> statusesFor(String method) => [
    ..._commonStatuses,
    if (method.toLowerCase().contains('deliver'))
      ..._deliveryStatuses
    else
      ..._pickupStatuses,
    'Cancelled',
  ];

  static bool isCompleted(Object? status) =>
      status == 'Delivered' || status == 'Picked up' || status == 'Completed';

  static String displayId(String id) => RecordIds.order(id);

  RefillOrder savedAt(DocumentReference<Map<String, dynamic>> doc) =>
      RefillOrder(
        id: displayId(doc.id),
        reference: doc,
        paymentStatus: payment == 'GCash' ? 'Pending review' : paymentStatus,
        hasGCashProof: payment == 'GCash',
        lines: lines,
        subtotal: subtotal,
        deposit: deposit,
        deliveryFee: deliveryFee,
        method: method,
        schedule: schedule,
        payment: payment,
        address: address,
        status: status,
        cancellationReason: cancellationReason,
        cancelledByShop: cancelledByShop,
        discount: discount,
        pointsRedeemed: pointsRedeemed,
        createdAt: createdAt,
      );

  Map<String, dynamic> toMap() => {
    'items': lines.map((line) => line.toMap()).toList(),
    'subtotal': subtotal,
    'discount': discount,
    'pointsRedeemed': pointsRedeemed,
    'containerDeposit': deposit,
    'deliveryFee': deliveryFee,
    'fulfillmentMethod': method,
    'schedule': schedule,
    'paymentMethod': payment,
    'address': address,
    'status': status,
  };

  factory RefillOrder.fromSnapshot(
    DocumentSnapshot<Map<String, dynamic>> doc,
  ) => RefillOrder.fromMap(doc.id, doc.data()!, reference: doc.reference);

  factory RefillOrder.fromMap(
    String id,
    Map<String, dynamic> data, {
    DocumentReference<Map<String, dynamic>>? reference,
  }) {
    final itemMaps = (data['items'] as List<dynamic>? ?? const [])
        .whereType<Map<String, dynamic>>();
    final rawCreatedAt = data['createdAt'];
    return RefillOrder(
      id: displayId(id),
      reference: reference,
      paymentStatus: data['paymentStatus'] as String? ?? '',
      hasGCashProof: data['hasGCashProof'] == true,
      lines: itemMaps.map(CartLine.fromMap).toList(),
      subtotal: (data['subtotal'] as num? ?? 0).toDouble(),
      discount: (data['discount'] as num? ?? 0).toDouble(),
      pointsRedeemed: (data['pointsRedeemed'] as num? ?? 0).toInt(),
      deposit: (data['containerDeposit'] as num? ?? 0).toInt(),
      deliveryFee: (data['deliveryFee'] as num? ?? 0).toDouble(),
      method: data['fulfillmentMethod'] as String? ?? 'Pickup',
      schedule: data['schedule'] as String? ?? '',
      payment: data['paymentMethod'] as String? ?? '',
      address: data['address'] as String? ?? '',
      status: data['status'] as String? ?? 'Placed',
      cancellationReason: (data['cancellationReason'] as String? ?? '').trim(),
      cancelledByShop: data['cancelledBy'] == 'admin',
      createdAt: rawCreatedAt is Timestamp ? rawCreatedAt.toDate() : null,
    );
  }
}
