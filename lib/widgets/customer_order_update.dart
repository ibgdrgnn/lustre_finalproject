import 'package:flutter/material.dart';

import '../core/app_colors.dart';
import '../models/refill_order.dart';
import 'notification_reads.dart';

extension CustomerOrderUpdate on RefillOrder {
  String get updateKey => '${reference?.id ?? id}/$status';
  bool get isActiveUpdate =>
      OrderGroup.forStatus(status) == OrderGroup.inProgress;
  bool get isCancellation => status.trim().toLowerCase() == 'cancelled';
  bool get hasCustomerUpdate => isActiveUpdate || isCancellation;
}

class CustomerOrderUpdateTile extends StatelessWidget {
  const CustomerOrderUpdateTile({
    super.key,
    required this.order,
    required this.unread,
    required this.onTap,
  });

  final RefillOrder order;
  final bool unread;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final cancelled = order.isCancellation;
    final tone = AlertTone.forOrder(order.status);
    final status = cancelled && order.cancelledByShop
        ? 'Cancelled by shop'
        : order.status;
    final title = '${order.id} · $status';
    final subtitle = cancelled
        ? [
            if (order.lines.isNotEmpty)
              '${order.lines.first.product.name}${order.lines.length > 1 ? " +${order.lines.length - 1} more" : ""}',
            if (order.cancellationReason.isNotEmpty)
              'Reason: ${order.cancellationReason}'
            else
              'This order was cancelled.',
          ].join('\n')
        : '${order.method} · ${order.schedule}';
    return ListTile(
      leading: CircleAvatar(
        backgroundColor: tone.surface,
        child: Icon(
          cancelled
              ? Icons.cancel_outlined
              : order.method.toLowerCase().contains('deliver')
              ? Icons.local_shipping_outlined
              : Icons.storefront_outlined,
          color: tone.ink,
        ),
      ),
      title: unread
          ? NewUpdate(
              title,
              tone: cancelled ? AlertTone.danger : AlertTone.success,
            )
          : Text(title),
      subtitle: Text(subtitle),
      trailing: const Icon(Icons.chevron_right),
      onTap: onTap,
    );
  }
}
