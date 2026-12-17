import 'package:flutter/material.dart';

import '../core/app_colors.dart';
import '../core/formatters.dart';
import '../models/cart_line.dart';
import '../models/product.dart';
import 'common_widgets.dart';

String refillName(Product product) {
  final suffix = ' - ${product.scent}';
  if (product.name.toLowerCase().endsWith(suffix.toLowerCase())) {
    return product.name.substring(0, product.name.length - suffix.length);
  }
  return product.name;
}

String itemCount(List<CartLine> lines) {
  final n = lines.fold<int>(0, (sum, line) => sum + line.quantity);
  return n == 1 ? '1 item' : '$n items';
}

class ReceiptPanel extends StatelessWidget {
  const ReceiptPanel({
    super.key,
    required this.children,
    this.title,
    this.icon,
    this.onTap,
    this.tone,
  });

  final List<Widget> children;
  final AlertTone? tone;
  final String? title;
  final IconData? icon;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => Material(
    clipBehavior: Clip.antiAlias,
    color: tone == null
        ? Colors.white
        : Color.lerp(Colors.white, tone!.surface, 0.65),
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(22),
      side: BorderSide(
        color: tone?.ink.withValues(alpha: 0.18) ?? const Color(0xFFDDEBE4),
      ),
    ),
    child: InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (title != null) ...[
              Row(
                children: [
                  if (icon != null) ...[
                    CircleAvatar(
                      radius: 17,
                      backgroundColor: tone?.surface ?? rrMint,
                      child: Icon(icon, size: 19, color: tone?.ink ?? rrGreen),
                    ),
                    const SizedBox(width: 10),
                  ],
                  Expanded(
                    child: Text(
                      title!,
                      style: const TextStyle(
                        color: rrInk,
                        fontSize: 17,
                        letterSpacing: -.35,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
            ],
            ...children,
          ],
        ),
      ),
    ),
  );
}

class RefillThumbnail extends StatelessWidget {
  const RefillThumbnail(this.product, {super.key, this.size = 60});
  final Product product;
  final double size;

  @override
  Widget build(BuildContext context) => Container(
    width: size,
    height: size * 1.15,
    padding: const EdgeInsets.all(4),
    decoration: BoxDecoration(
      color: Colors.white,
      border: Border.all(color: const Color(0xFFE1ECE6)),
      borderRadius: BorderRadius.circular(15),
    ),
    child: ClipRRect(
      borderRadius: BorderRadius.circular(11),
      child: buildProductImage(
        product: product,
        fit: BoxFit.contain,
        iconSize: 26,
      ),
    ),
  );
}

class RefillRow extends StatelessWidget {
  const RefillRow(this.line, {super.key, this.onDelta});
  final CartLine line;
  final ValueChanged<int>? onDelta;

  @override
  Widget build(BuildContext context) {
    final title = refillName(line.product);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            RefillThumbnail(line.product, size: onDelta == null ? 52 : 68),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(
                      fontWeight: FontWeight.w800,
                      fontSize: 15,
                      color: rrInk,
                      height: 1.2,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    [
                      if (line.scent.isNotEmpty &&
                          !title.toLowerCase().contains(
                            line.scent.toLowerCase(),
                          ))
                        line.scent,
                      line.size,
                    ].join(' · '),
                    style: const TextStyle(
                      fontSize: 13,
                      color: rrDeepGreen,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    line.borrowBottle ? 'Borrowed bottle' : 'Own container',
                    style: const TextStyle(color: rrMuted, fontSize: 12),
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 9),
        if (onDelta != null)
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 8,
            children: [
              DecoratedBox(
                decoration: BoxDecoration(
                  color: rrCanvas,
                  borderRadius: BorderRadius.circular(50),
                ),
                child: QuantityControl(
                  quantity: line.quantity,
                  onChange: (next) => onDelta!(next - line.quantity),
                ),
              ),
              Text(
                peso(line.total),
                style: const TextStyle(
                  fontWeight: FontWeight.w800,
                  color: rrGreen,
                  fontSize: 18,
                ),
              ),
            ],
          )
        else
          Row(
            children: [
              Expanded(
                child: Text(
                  '${line.quantity} × ${peso(line.unitPrice)}',
                  style: const TextStyle(color: rrMuted, fontSize: 13),
                ),
              ),
              Text(
                peso(line.total),
                style: const TextStyle(
                  color: rrInk,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          ),
      ],
    );
  }
}

class ReceiptProgress extends StatelessWidget {
  const ReceiptProgress({super.key, required this.status});
  final String status;

  @override
  Widget build(BuildContext context) {
    final normalized = status.toLowerCase().trim();
    if (normalized == 'cancelled' || normalized == 'canceled') {
      return Text(
        'Order cancelled',
        textAlign: TextAlign.center,
        style: TextStyle(
          color: Colors.red.shade800,
          fontWeight: FontWeight.w700,
        ),
      );
    }
    final index = switch (normalized) {
      'confirmed' => 1,
      'preparing' => 2,
      'ready for pickup' ||
      'out for delivery' ||
      'delivered' ||
      'picked up' ||
      'completed' => 3,
      _ => 0,
    };
    final last = switch (normalized) {
      'delivered' => 'Delivered',
      'out for delivery' => 'On the way',
      'completed' => 'Complete',
      'picked up' => 'Picked up',
      _ => 'Ready',
    };
    final labels = ['Placed', 'Confirmed', 'Preparing', last];
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (var i = 0; i < labels.length; i++)
          Expanded(
            child: Column(
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Divider(
                        height: 2,
                        thickness: 2,
                        color: i == 0
                            ? Colors.transparent
                            : i <= index
                            ? rrGreen
                            : rrMint,
                      ),
                    ),
                    CircleAvatar(
                      radius: 9,
                      backgroundColor: i <= index ? rrGreen : rrMint,
                      child: i <= index
                          ? const Icon(
                              Icons.check_rounded,
                              size: 13,
                              color: Colors.white,
                            )
                          : null,
                    ),
                    Expanded(
                      child: Divider(
                        height: 2,
                        thickness: 2,
                        color: i == labels.length - 1
                            ? Colors.transparent
                            : i < index
                            ? rrGreen
                            : rrMint,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    labels[i],
                    style: TextStyle(
                      color: i <= index ? rrDeepGreen : rrMuted,
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

class ReceiptFooter extends StatelessWidget {
  const ReceiptFooter({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: const BoxDecoration(
      color: Colors.white,
      border: Border(top: BorderSide(color: Color(0xFFE1ECE6))),
    ),
    child: SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 14),
        child: child,
      ),
    ),
  );
}
