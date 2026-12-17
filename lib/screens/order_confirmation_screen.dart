import 'package:flutter/material.dart';

import '../core/app_colors.dart';
import '../core/formatters.dart';
import '../models/refill_order.dart';
import '../widgets/common_widgets.dart';
import '../widgets/ronda_ui.dart';
import '../widgets/shopping_widgets.dart';
import 'order_details_screen.dart';

class OrderConfirmationScreen extends StatelessWidget {
  const OrderConfirmationScreen({
    super.key,
    required this.order,
    required this.onViewBottles,
  });
  final RefillOrder order;
  final VoidCallback onViewBottles;
  @override
  Widget build(BuildContext context) {
    final ref = order.reference;
    if (ref == null) return _receipt(context, order);
    return StreamBuilder(
      stream: ref.snapshots(),
      builder: (context, snapshot) => _receipt(
        context,
        snapshot.data?.exists == true
            ? RefillOrder.fromSnapshot(snapshot.data!)
            : order,
      ),
    );
  }

  Widget _receipt(BuildContext context, RefillOrder order) => Scaffold(
    appBar: AppBar(title: const Text('Order status')),
    body: ListView(
      padding: const EdgeInsets.fromLTRB(20, 6, 20, 28),
      children: [
        RondaHero(
          eyebrow: order.id,
          title: order.status == 'Cancelled'
              ? 'Order cancelled'
              : 'Order received!',
          subtitle: order.status == 'Cancelled'
              ? 'View order details for your cancellation record.'
              : 'We’ll keep you updated as we prepare your refills for ${order.method.toLowerCase()}.',
          artwork: TweenAnimationBuilder<double>(
            tween: Tween(begin: 0.6, end: 1),
            duration: const Duration(milliseconds: 520),
            curve: Curves.easeOutBack,
            builder: (_, scale, child) =>
                Transform.scale(scale: scale, child: child),
            child: CircleAvatar(
              radius: 30,
              backgroundColor: rrMint,
              child: Icon(
                order.status == 'Cancelled'
                    ? Icons.cancel_outlined
                    : Icons.check_rounded,
                size: 36,
                color: rrDeepGreen,
              ),
            ),
          ),
        ),
        const SizedBox(height: 16),
        ReceiptPanel(
          title: 'Order summary',
          icon: Icons.receipt_long_outlined,
          children: [
            PriceRow(label: 'Refills', value: itemCount(order.lines)),
            for (final (index, line) in order.lines.indexed) ...[
              if (index > 0) const Divider(height: 20),
              RefillRow(line),
            ],
            if (order.lines.isNotEmpty) const Divider(height: 24),
            PriceRow(
              label: order.method == 'Pickup'
                  ? 'Pickup window'
                  : 'Delivery window',
              value: order.schedule,
            ),
            if (order.method == 'Delivery' && order.address.isNotEmpty)
              PriceRow(label: 'Delivery address', value: order.address),
            PriceRow(label: 'Payment', value: order.payment),
            PriceRow(label: 'Total', value: peso(order.total), bold: true),
            if (order.payment == 'GCash')
              const Padding(
                padding: EdgeInsets.only(top: 10),
                child: Text(
                  'GCash screenshot submitted for review.',
                  style: TextStyle(
                    color: rrAlertAmber,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            const Divider(height: 28),
            const Text(
              'Order progress',
              style: TextStyle(fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 14),
            ReceiptProgress(status: order.status),
          ],
        ),
        if (order.deposit > 0 && order.status != 'Cancelled')
          Padding(
            padding: const EdgeInsets.only(top: 18),
            child: Material(
              color: AlertTone.warning.surface,
              borderRadius: BorderRadius.circular(16),
              clipBehavior: Clip.antiAlias,
              child: ListTile(
                onTap: onViewBottles,
                leading: Icon(Icons.recycling, color: AlertTone.warning.ink),
                title: Text(
                  'View borrowed bottles',
                  style: TextStyle(
                    color: AlertTone.warning.ink,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                subtitle: const Text(
                  'Open My Ronda to check your deposit and show your return QR to staff.',
                ),
                trailing: Icon(
                  Icons.chevron_right_rounded,
                  color: AlertTone.warning.ink,
                ),
              ),
            ),
          ),
        const SizedBox(height: 25),
        OutlinedButton.icon(
          onPressed: () => openOrderDetails(context, order),
          icon: const Icon(Icons.receipt_long_outlined),
          label: const Text('View order details'),
        ),
        const SizedBox(height: 8),
        PrimaryButton(
          label: 'View my orders',
          onPressed: () =>
              Navigator.of(context).popUntil((route) => route.isFirst),
        ),
      ],
    ),
  );
}
