import 'package:flutter/material.dart';

import '../core/app_colors.dart';
import '../core/formatters.dart';
import '../models/cart_line.dart';
import '../widgets/common_widgets.dart';
import '../widgets/ronda_ui.dart';
import '../widgets/shopping_widgets.dart';

class CartScreen extends StatelessWidget {
  const CartScreen({
    super.key,
    required this.lines,
    required this.subtotal,
    required this.deposit,
    required this.onQuantity,
    required this.onCheckout,
    required this.onBrowse,
  });
  final List<CartLine> lines;
  final double subtotal;
  final int deposit;
  final void Function(CartLine, int) onQuantity;
  final VoidCallback onCheckout;
  final VoidCallback onBrowse;

  @override
  Widget build(BuildContext context) {
    final count = itemCount(lines);
    final borrowed = lines
        .where((line) => line.borrowBottle)
        .fold<int>(0, (n, line) => n + line.quantity);
    return Scaffold(
      appBar: AppBar(title: const Text('Shopping bag')),
      body: lines.isEmpty
          ? EmptyState(
              icon: Icons.shopping_bag_outlined,
              title: 'Your bag is empty',
              message: 'Choose a refill to get started.',
              action: 'Browse products',
              onTap: onBrowse,
            )
          : ListView(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
              children: [
                RondaSectionTitle(count, action: 'Add more', onTap: onBrowse),
                const SizedBox(height: 12),
                for (final line in lines) ...[
                  ReceiptPanel(
                    key: ValueKey(line.key),
                    children: [
                      RefillRow(
                        line,
                        onDelta: (delta) => onQuantity(line, delta),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                ],
                const SizedBox(height: 6),
                ReceiptPanel(
                  title: 'Bag summary',
                  icon: Icons.receipt_long_rounded,
                  children: [
                    PriceRow(label: 'Refills', value: peso(subtotal)),
                    if (deposit > 0)
                      PriceRow(
                        label: 'Bottle deposits × $borrowed',
                        value: peso(deposit),
                      ),
                    const PriceRow(label: 'Store pickup', value: 'Free'),
                    const Divider(height: 24),
                    PriceRow(
                      label: 'Estimated total',
                      value: peso(subtotal + deposit),
                      bold: true,
                    ),
                    const SizedBox(height: 6),
                    const Text(
                      'Choose pickup or delivery at checkout.',
                      style: TextStyle(color: rrMuted, fontSize: 12),
                    ),
                  ],
                ),
                if (deposit > 0)
                  const InfoCard(
                    tone: AlertTone.info,
                    icon: Icons.recycling_rounded,
                    title: 'Get your deposit back',
                    message: 'Return each borrowed bottle to the shop for inspection and a ₱50 refund.',
                  ),
              ],
            ),
      bottomNavigationBar: lines.isEmpty
          ? null
          : ReceiptFooter(
              child: PrimaryButton(
                label: 'Checkout · ${peso(subtotal + deposit)}',
                onPressed: onCheckout,
              ),
            ),
    );
  }
}
