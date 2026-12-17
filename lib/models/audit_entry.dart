import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';

import '../core/admin_access.dart';
import '../core/record_ids.dart';
import 'refill_order.dart';

typedef AuditCustomer = ({String name, DateTime? createdAt});

String? auditCustomerName(Map<String, dynamic> profile) {
  for (final key in ['displayName', 'name', 'preferredName']) {
    final value = profile[key];
    if (value is String && value.trim().isNotEmpty) return value.trim();
  }
  return null;
}

enum AuditArea {
  orders('Orders'),
  refunds('Refunds'),
  products('Products'),
  bottles('Bottles'),
  customers('Customers'),
  settings('Settings');

  const AuditArea(this.label);
  final String label;
}

/// Only include safe summaries. Never serialize an entire Firestore document.
class AuditChange {
  const AuditChange(this.area, this.action, this.subject, this.detail);

  final AuditArea area;
  final String action;
  final String subject;
  final String detail;

  static AuditChange? forUpdate(
    AuditArea area,
    String id,
    Map<String, dynamic>? previous,
    Map<String, dynamic> patch,
  ) {
    final before = previous ?? const <String, dynamic>{};
    bool changed(String key) {
      if (!patch.containsKey(key)) return false;
      final old = before[key], value = patch[key];
      return old is List && value is List
          ? !listEquals(old, value)
          : old != value;
    }

    if (!patch.keys.any((key) => key != 'updatedAt' && changed(key)))
      return null;
    switch (area) {
      case AuditArea.orders:
        final refund = patch['refundStatus'] == 'Pending review';
        return AuditChange(
          area,
          'Order status changed',
          RefillOrder.displayId(id),
          '${before["status"] ?? "Placed"} → ${patch["status"]}${refund ? " · Refund pending review" : ""}',
        );
      case AuditArea.refunds:
        return AuditChange(
          area,
          'Refund reviewed',
          RefillOrder.displayId(id),
          '${before["refundStatus"]} → ${patch["refundStatus"]}',
        );
      case AuditArea.bottles:
        final returned = patch['status'] == 'Returned';
        final from = switch (before['status']) {
          'Returned' => 'Returned',
          'Return requested' => 'Requested',
          _ => 'On loan',
        };
        final order = before['orderId'];
        return AuditChange(
          area,
          returned ? 'Bottle returned' : 'Bottle return corrected',
          [
            before['productName'] ?? 'Bottle',
            if (order is String && order.isNotEmpty)
              RefillOrder.displayId(order),
          ].join(' · '),
          '$from → ${returned ? "Returned" : "On loan"}',
        );
      case AuditArea.customers:
        final enabled =
            patch['isActive'] ?? (patch['accountStatus'] == 'Active');
        return AuditChange(
          area,
          enabled ? 'Customer enabled' : 'Customer disabled',
          'Customer ${RecordIds.profileCode(before)}'.trim(),
          enabled ? 'Account access enabled' : 'Account access disabled',
        );
      case AuditArea.products:
        final name = patch['name'] ?? before['name'] ?? 'Product';
        final scent = patch['scent'] ?? before['scent'] ?? '';
        if (before['isActive'] == false && patch['isActive'] == true) {
          return AuditChange(
            area,
            'Product restored',
            scent == '' || '$name'.endsWith(' - $scent')
                ? '$name'
                : '$name · $scent',
            'Restored to the active catalog',
          );
        }
        final archived = patch['isActive'] == false;
        final created = previous == null && !archived;
        final fields = [
          if (changed('name')) 'Name',
          if (changed('category')) 'Category',
          if (changed('scent') || changed('varieties')) 'Variety',
          if (changed('stockLabel'))
            'Stock: ${before["stockLabel"] ?? "Unset"} → ${patch["stockLabel"]}',
          if (changed('prices'))
            'Prices: ${before["prices"] ?? "Unset"} → ${patch["prices"]}',
          if (changed('description')) 'Description',
          if (changed('imageUrl')) 'Photo',
          if (changed('isActive') && !archived) 'Active',
        ];
        return AuditChange(
          area,
          archived
              ? 'Product archived'
              : created
              ? 'Product added'
              : 'Product edited',
          scent == '' || '$name'.endsWith(' - $scent')
              ? '$name'
              : '$name · $scent',
          archived
              ? 'Removed from the active catalog'
              : created
              ? '${patch["category"] ?? "Catalog"} · ${patch["stockLabel"] ?? "Active"}'
              : fields.isEmpty
              ? 'Product details changed'
              : fields.join(' · '),
        );
      case AuditArea.settings:
        const labels = {
          'name': 'Shop name',
          'address': 'Address',
          'phone': 'Phone',
          'hours': 'Hours',
          'logoUrl': 'Shop photo',
          'deliveryFee': 'Delivery fee',
          'freeDeliveryMin': 'Free delivery minimum',
          'announcement': 'Announcement',
          'isOpen': 'Order availability',
        };
        final fields = labels.keys
            .where(changed)
            .map((key) => labels[key]!)
            .join(' · ');
        return AuditChange(
          area,
          'Shop settings updated',
          'Shop settings',
          fields.isEmpty ? 'Store information changed' : fields,
        );
    }
  }
}

class AuditEntry {
  final String id;

  const AuditEntry({
    this.id = '',
    required this.change,
    required this.targetId,
    required this.actorId,
    required this.actorEmail,
    required this.createdAt,
  });

  final AuditChange change;
  final String targetId;
  final String actorId;
  final String actorEmail;
  final DateTime? createdAt;

  factory AuditEntry.fromMap(Map<String, dynamic> data, {String id = ''}) {
    final time = data['createdAt'];
    return AuditEntry(
      id: id,
      change: AuditChange(
        AuditArea.values.byName(data['area']),
        data['action'],
        data['subject'],
        data['detail'],
      ),
      targetId: data['targetId'],
      actorId: data['actorId'],
      actorEmail: data['actorEmail'],
      createdAt: time is Timestamp ? time.toDate().toLocal() : null,
    );
  }

  String get adminId => adminAccountId(actorId);
  String get actor => actorEmail.isEmpty ? adminId : actorEmail;

  String displaySubject(Map<String, AuditCustomer> customerNames) {
    if (change.area != AuditArea.customers) return change.subject;
    final customer = customerNames[targetId];
    // A reset can reuse the code. Only resolve names for the original profile.
    final joined = customer?.createdAt;
    if (joined != null && (createdAt == null || createdAt!.isBefore(joined))) {
      return 'Previous customer';
    }
    return customer?.name ?? 'Customer name unavailable';
  }

  bool matches(
    String query, {
    Map<String, AuditCustomer> customerNames = const {},
  }) => [
    id,
    change.action,
    displaySubject(customerNames),
    change.subject,
    change.detail,
    change.area.label,
    targetId,
    adminId,
    actorId,
    actorEmail,
  ].any((field) => field.toLowerCase().contains(query.trim().toLowerCase()));
}
