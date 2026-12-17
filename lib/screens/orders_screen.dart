import 'package:flutter/material.dart';

import '../core/app_colors.dart';
import '../core/formatters.dart';
import '../models/refill_order.dart';
import '../widgets/common_widgets.dart';
import '../widgets/shopping_widgets.dart';
import 'order_details_screen.dart';
import '../widgets/order_cancellation.dart';

class OrdersScreen extends StatefulWidget {
  const OrdersScreen({super.key, required this.orders, this.onReorder});
  final List<RefillOrder> orders;
  final ValueChanged<RefillOrder>? onReorder;
  @override
  State<OrdersScreen> createState() => _OrdersScreenState();
}

class _OrdersScreenState extends State<OrdersScreen> {
  String _filter = 'All';

  static bool _active(RefillOrder order) => !const {
    'delivered',
    'completed',
    'picked up',
    'cancelled',
    'canceled',
  }.contains(order.status.trim().toLowerCase());

  @override
  Widget build(BuildContext context) {
    final orders = widget.orders
        .where(
          (order) => switch (_filter) {
            'In progress' => _active(order),
            'History' => !_active(order),
            _ => true,
          },
        )
        .toList();
    return Scaffold(
      appBar: AppBar(title: const Text('My orders')),
      body: widget.orders.isEmpty
          ? const EmptyState(
              icon: Icons.receipt_long_outlined,
              title: 'No orders yet',
              message: 'Your refill orders and their status will show here.',
            )
          : Column(
              children: [
                SizedBox(
                  height: 54,
                  child: ListView(
                    scrollDirection: Axis.horizontal,
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    children: [
                      for (final label in ['All', 'In progress', 'History'])
                        Padding(
                          padding: const EdgeInsets.only(right: 8),
                          child: ChoiceChip(
                            showCheckmark: false,
                            label: Text(label),
                            selected: _filter == label,
                            selectedColor: rrDeepGreen,
                            backgroundColor: Colors.white,
                            labelStyle: TextStyle(
                              color: _filter == label ? Colors.white : rrInk,
                              fontWeight: FontWeight.w700,
                              fontSize: 13,
                            ),
                            shape: const StadiumBorder(),
                            side: BorderSide(
                              color: _filter == label
                                  ? rrDeepGreen
                                  : const Color(0xFFDDEBE4),
                            ),
                            onSelected: (_) => setState(() => _filter = label),
                          ),
                        ),
                    ],
                  ),
                ),
                Expanded(
                  child: orders.isEmpty
                      ? EmptyState(
                          icon: Icons.receipt_long_outlined,
                          title: _filter == 'History'
                              ? 'No past orders'
                              : 'No orders in progress',
                          message: 'Choose All to see every order.',
                        )
                      : ListView.separated(
                          key: PageStorageKey(_filter),
                          padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
                          itemCount: orders.length,
                          separatorBuilder: (_, _) =>
                              const SizedBox(height: 14),
                          itemBuilder: (context, index) => _OrderCard(
                            order: orders[index],
                            onReorder: widget.onReorder,
                          ),
                        ),
                ),
              ],
            ),
    );
  }
}

class _OrderCard extends StatelessWidget {
  const _OrderCard({required this.order, required this.onReorder});
  final RefillOrder order;
  final ValueChanged<RefillOrder>? onReorder;

  @override
  Widget build(BuildContext context) {
    final tone = AlertTone.forOrder(order.status);
    final delivery = order.method.toLowerCase().contains('deliver');
    final date = order.createdAt?.toLocal();
    final product = order.lines.firstOrNull?.product;
    return ReceiptPanel(
      onTap: () => openOrderDetails(context, order),
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                order.id,
                style: const TextStyle(
                  fontWeight: FontWeight.w800,
                  letterSpacing: .2,
                  fontSize: 14,
                  color: rrInk,
                ),
              ),
            ),
            Expanded(
              child: Align(
                alignment: Alignment.centerRight,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: tone.surface,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 6,
                    ),
                    child: Text(
                      order.status,
                      style: TextStyle(
                        fontSize: 11,
                        color: tone.ink,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 4),
            const Icon(Icons.chevron_right_rounded, color: rrGreen, size: 21),
          ],
        ),
        const SizedBox(height: 14),
        Row(
          children: [
            if (product != null) ...[
              RefillThumbnail(product, size: 58),
              const SizedBox(width: 12),
            ],
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (product != null)
                    Text(
                      [
                        refillName(product),
                        if (order.lines.length > 1)
                          '+${order.lines.length - 1} more',
                      ].join(' '),
                      style: const TextStyle(
                        fontWeight: FontWeight.w700,
                        color: rrInk,
                        height: 1.2,
                      ),
                    ),
                  const SizedBox(height: 4),
                  Text(
                    [
                      itemCount(order.lines),
                      if (date != null)
                        MaterialLocalizations.of(context)
                            .formatMediumDate(date),
                    ].join(' · '),
                    style: const TextStyle(fontSize: 12, color: rrMuted),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    peso(order.total),
                    style: const TextStyle(
                      color: rrGreen,
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  if (order.discount > 0)
                    Text(
                      'Saved ${peso(order.discount)}',
                      style: const TextStyle(color: rrDeepGreen, fontSize: 12),
                    ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(
            color: rrCanvas,
            borderRadius: BorderRadius.circular(14),
          ),
          child: Row(
            children: [
              Icon(
                delivery
                    ? Icons.local_shipping_outlined
                    : Icons.storefront_outlined,
                color: rrGreen,
                size: 18,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  [
                    order.method,
                    if (order.schedule.isNotEmpty) order.schedule,
                  ].join(' · '),
                  style: const TextStyle(fontSize: 12, color: rrInk),
                ),
              ),
            ],
          ),
        ),
        if (!const {
          'cancelled',
          'canceled',
        }.contains(order.status.trim().toLowerCase())) ...[
          const SizedBox(height: 16),
          ReceiptProgress(status: order.status),
        ],
        const Divider(height: 22),
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 4,
          children: [
            TextButton.icon(
              onPressed: () => openOrderDetails(context, order),
              icon: const Icon(Icons.receipt_long_outlined, size: 18),
              label: const Text('View details'),
            ),
            if (order.status == 'Placed' && order.reference != null)
              OrderCancellation(
                key: ValueKey(order.reference!.path),
                order: order,
                admin: false,
                data: const {},
              ),
            if (onReorder != null &&
                order.lines.isNotEmpty &&
                order.status.trim().toLowerCase() == 'delivered')
              OutlinedButton.icon(
                onPressed: () => onReorder!(order),
                icon: const Icon(Icons.replay_rounded, size: 16),
                label: const Text('Reorder'),
                style: OutlinedButton.styleFrom(
                  foregroundColor: rrGreen,
                  side: const BorderSide(color: rrGreen),
                  visualDensity: VisualDensity.compact,
                ),
              ),
          ],
        ),
      ],
    );
  }
}
