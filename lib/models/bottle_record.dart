import 'package:cloud_firestore/cloud_firestore.dart';

class BottleRecord {
  const BottleRecord({
    required this.id,
    required this.orderId,
    required this.productName,
    required this.size,
    required this.deposit,
    required this.status,
    required this.returnDue,
    this.borrowedAt,
  });

  final String id;
  final String orderId;
  final String productName;
  final String size;
  final int deposit;
  final String status;
  final String returnDue;
  final Timestamp? borrowedAt;

  static const qrPrefix = 'refillronda:bottle:';
  // A reused bottle number must not validate a QR from a previous loan.
  static String _payload(String id, Timestamp? issued) =>
      issued == null ? id : '$id:${issued.microsecondsSinceEpoch}';

  String get qrData => '$qrPrefix${_payload(id, borrowedAt)}';
  String get shortCode => manualCode(id);
  static String manualCode(String id) {
    if (id.startsWith('BTL-')) return id;
    return (id.length > 10 ? id.substring(0, 10) : id).toUpperCase();
  }

  // Previously issued passes must still match the complete case-sensitive ID.
  static bool matchesCode(
    String id,
    String input, {
    Timestamp? borrowedAt,
    String? legacyId,
    String? previousId,
  }) {
    final code = input.trim();
    if (code.isEmpty) return false;
    final ids = [id, ?legacyId, ?previousId];
    if (code.toLowerCase().startsWith(qrPrefix)) {
      final payload = code.substring(qrPrefix.length);
      if (borrowedAt != null) return payload == _payload(id, borrowedAt);
      return payload.isNotEmpty && ids.contains(payload);
    }
    final normalized = code.toUpperCase();
    return ids.any(
      (value) =>
          value.toUpperCase() == normalized ||
          (!value.startsWith('BTL-') &&
              (code.length == 8 || code.length == 10) &&
              manualCode(value).startsWith(normalized)),
    );
  }

  factory BottleRecord.fromMap(String id, Map<String, dynamic> data) =>
      BottleRecord(
        id: id,
        borrowedAt: data['borrowedAt'] as Timestamp?,
        orderId: data['orderId'] as String? ?? '',
        productName: data['productName'] as String? ?? 'Reusable bottle',
        size: data['size'] as String? ?? '1 L',
        deposit: (data['deposit'] as num? ?? 50).toInt(),
        status: data['status'] as String? ?? 'Borrowed',
        returnDue: data['returnDue'] as String? ?? 'Return when convenient',
      );
}
