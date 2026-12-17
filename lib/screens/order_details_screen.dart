import 'package:flutter/material.dart';

import '../widgets/order_cancellation.dart';

import '../core/app_colors.dart';
import '../core/formatters.dart';
import '../models/refill_order.dart';
import '../services/gcash_proof_service.dart';
import '../widgets/common_widgets.dart';
import '../widgets/gcash_proof.dart';
import '../widgets/ronda_ui.dart';
import '../widgets/shopping_widgets.dart';

void openOrderDetails(
  BuildContext context,
  RefillOrder order, {
  bool admin = false,
}) {
  final ref = order.reference;
  final updates = ref?.snapshots();
  final customer = admin ? ref?.parent.parent?.get() : null;
  Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) => Scaffold(
        appBar: AppBar(title: const Text('Order details')),
        body: SafeArea(
          child: StreamBuilder(
            stream: updates,
            builder: (context, snapshot) {
              if (snapshot.hasError) {
                return const Center(child: Text('Unable to load this order.'));
              }
              final doc = snapshot.data;
              if (doc != null && !doc.exists) {
                return const Center(
                  child: Text('This order is no longer available.'),
                );
              }
              final current = doc == null
                  ? order
                  : RefillOrder.fromSnapshot(doc);
              final cancelled = const {
                'cancelled',
                'canceled',
              }.contains(current.status.trim().toLowerCase());
              final date = current.createdAt?.toLocal();
              final local = MaterialLocalizations.of(context);
              final delivery = current.method.toLowerCase().contains('deliver');
              return ListView(
                padding: const EdgeInsets.fromLTRB(20, 6, 20, 28),
                children: [
                  RondaHero(
                    eyebrow: current.id,
                    title: current.status,
                    subtitle: date == null
                        ? null
                        : 'Ordered ${local.formatMediumDate(date)} · ${local.formatTimeOfDay(TimeOfDay.fromDateTime(date))}',
                    artwork: CircleAvatar(
                      radius: 26,
                      backgroundColor: AlertTone.forOrder(current.status)
                          .surface,
                      child: Icon(
                        cancelled
                            ? Icons.cancel_outlined
                            : delivery
                            ? Icons.local_shipping_outlined
                            : Icons.storefront_outlined,
                        size: 26,
                        color: AlertTone.forOrder(current.status).ink,
                      ),
                    ),
                    child: cancelled
                        ? null
                        : Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 14,
                            ),
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(15),
                            ),
                            child: ReceiptProgress(status: current.status),
                          ),
                  ),
                  const SizedBox(height: 16),
                  if (ref != null && cancelled) ...[
                    OrderCancellation(
                      order: current,
                      admin: admin,
                      data: doc?.data() ?? const {},
                    ),
                    const SizedBox(height: 14),
                  ],
                  if (customer != null) ...[
                    FutureBuilder(
                      future: customer,
                      builder: (context, profile) {
                        final data = profile.data?.data();
                        final contact = [
                          data?['displayName'] ?? doc?.data()?['customerName'],
                          data?['phoneNumber'],
                          data?['email'],
                        ].whereType<String>().where((v) => v.trim().isNotEmpty);
                        return ReceiptPanel(
                          title: 'Customer',
                          icon: Icons.person_outline,
                          children: [
                            if (profile.connectionState ==
                                ConnectionState.waiting)
                              const LinearProgressIndicator()
                            else if (contact.isEmpty)
                              const Text('Customer details unavailable')
                            else
                              for (final value in contact)
                                SelectableText(value),
                          ],
                        );
                      },
                    ),
                    const SizedBox(height: 14),
                  ],
                  ReceiptPanel(
                    title: current.method,
                    tone: delivery ? AlertTone.info : AlertTone.success,
                    icon: delivery
                        ? Icons.local_shipping_outlined
                        : Icons.storefront_outlined,
                    children: [
                      Text(
                        current.schedule.isEmpty
                            ? 'No schedule recorded'
                            : current.schedule,
                      ),
                      if (delivery && current.address.isNotEmpty) ...[
                        const SizedBox(height: 6),
                        SelectableText(current.address),
                      ],
                    ],
                  ),
                  const SizedBox(height: 14),
                  ReceiptPanel(
                    title: 'Refills · ${itemCount(current.lines)}',
                    icon: Icons.shopping_bag_outlined,
                    children: [
                      if (current.lines.isEmpty)
                        const Text('No item details recorded'),
                      for (final (index, line) in current.lines.indexed) ...[
                        if (index > 0) const Divider(height: 24),
                        RefillRow(line),
                      ],
                    ],
                  ),
                  const SizedBox(height: 14),
                  ReceiptPanel(
                    title: 'Payment',
                    icon: Icons.account_balance_wallet_outlined,
                    children: [
                      if (current.payment.isNotEmpty)
                        PriceRow(label: 'Method', value: current.payment),
                      if (current.paymentStatus.isNotEmpty)
                        PriceRow(
                          label: 'Payment status',
                          value: current.paymentStatus,
                        ),
                      if (current.hasGCashProof && ref != null)
                        TextButton.icon(
                          onPressed: () =>
                              showGCashProof(context, loadGCashProof(ref)),
                          icon: const Icon(Icons.image_outlined),
                          label: const Text('View GCash screenshot'),
                        ),
                      const Divider(height: 20),
                      PriceRow(
                        label: 'Refills subtotal',
                        value: peso(current.subtotal),
                      ),
                      if (current.discount > 0)
                        PriceRow(
                          label: 'Discount',
                          value: '-${peso(current.discount)}',
                        ),
                      if (current.pointsRedeemed > 0)
                        Text(
                          '${current.pointsRedeemed} reward points used',
                          style: const TextStyle(fontSize: 12, color: rrMuted),
                        ),
                      if (current.deposit > 0)
                        PriceRow(
                          label: 'Refundable deposits',
                          value: peso(current.deposit),
                        ),
                      if (delivery || current.deliveryFee > 0)
                        PriceRow(
                          label: 'Delivery fee',
                          value: peso(current.deliveryFee),
                        ),
                      const Divider(height: 20),
                      PriceRow(
                        label: 'Order total',
                        value: peso(current.total),
                        bold: true,
                      ),
                    ],
                  ),
                ],
              );
            },
          ),
        ),
      ),
    ),
  );
}
