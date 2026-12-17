import 'package:flutter/material.dart';

import '../core/app_colors.dart';
import '../models/refill_order.dart';
import 'order_cancellation.dart';

Future<void> showAdminOrderStatus(
  BuildContext context,
  RefillOrder order,
  Future<void> Function(String, String?) save,
) async {
  if (order.status == 'Cancelled') return;
  final next = await showModalBottomSheet<String>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
    ),
    builder: (sheet) => SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              child: Text(
                'Update order status',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                  color: rrInk,
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: Text(
                '${order.id} · ${order.method}',
                style: const TextStyle(color: rrMuted),
              ),
            ),
            const SizedBox(height: 6),
            for (final status in RefillOrder.statusesFor(order.method))
              ListTile(
                leading: CircleAvatar(
                  radius: 14,
                  backgroundColor: AlertTone.forOrder(status).surface,
                  child: Icon(
                    status == order.status
                        ? Icons.radio_button_checked
                        : Icons.radio_button_unchecked,
                    size: 16,
                    color: AlertTone.forOrder(status).ink,
                  ),
                ),
                title: Text(status),
                selected: status == order.status,
                onTap: () => Navigator.pop(sheet, status),
              ),
          ],
        ),
      ),
    ),
  );
  if (next == null || next == order.status || !context.mounted) return;
  String? reason;
  if (next == 'Cancelled') {
    reason = await askShopCancellationReason(context, order);
    if (reason == null || !context.mounted) return;
  }
  final messenger = ScaffoldMessenger.of(context);
  SnackBar notice;
  try {
    await save(next, reason);
    notice = SnackBar(
      backgroundColor: rrDeepGreen,
      content: Text('Order #${order.id} updated to $next.'),
    );
  } catch (_) {
    notice = const SnackBar(
      backgroundColor: rrAlertRed,
      content: Text('Could not update order. Please try again.'),
    );
  }
  if (messenger.mounted) {
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(notice);
  }
}
