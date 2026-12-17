import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../core/app_colors.dart';
import '../core/formatters.dart';
import '../models/cart_line.dart';
import '../models/product.dart';

IconData categoryIcon(String name) => switch (name) {
  'Laundry' => Icons.local_laundry_service_outlined,
  'Kitchen' => Icons.soup_kitchen_outlined,
  'Personal care' => Icons.spa_outlined,
  'Favorites' => Icons.favorite_outline_rounded,
  'All' || 'All refills' => Icons.grid_view_rounded,
  _ => Icons.cleaning_services_outlined,
};

class BagAction extends StatelessWidget {
  const BagAction({super.key, required this.count, required this.onTap});
  final int count;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => IconButton(
    onPressed: onTap,
    tooltip: 'Cart',
    icon: Badge(
      isLabelVisible: count > 0,
      label: Text('$count'),
      child: const CircleAvatar(
        radius: 19,
        backgroundColor: rrGreen,
        child: Icon(Icons.shopping_bag_outlined, color: Colors.white, size: 21),
      ),
    ),
  );
}

String productTitle(Product product) {
  final suffix = ' - ${product.scent}';
  return product.name.toLowerCase().endsWith(suffix.toLowerCase())
      ? product.name.substring(0, product.name.length - suffix.length)
      : product.name;
}

class CategoryTile extends StatelessWidget {
  const CategoryTile({
    super.key,
    required this.label,
    required this.icon,
    this.onTap,
  });
  final String label;
  final IconData icon;
  final VoidCallback? onTap;
  @override
  Widget build(BuildContext context) => InkWell(
    borderRadius: BorderRadius.circular(16),
    onTap: onTap,
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 58,
          height: 58,
          decoration: BoxDecoration(
            color: const Color(0xFFE1F2E9),
            borderRadius: BorderRadius.circular(20),
          ),
          child: Center(child: Icon(icon, color: rrDeepGreen, size: 28)),
        ),
        const SizedBox(height: 7),
        Text(
          label,
          textAlign: TextAlign.center,
          style: const TextStyle(
            fontSize: 12,
            height: 1.2,
            fontWeight: FontWeight.w600,
            color: rrInk,
            letterSpacing: -.15,
          ),
        ),
      ],
    ),
  );
}

class ProductCard extends StatelessWidget {
  const ProductCard({
    super.key,
    required this.product,
    required this.onTap,
    this.horizontal = false,
    this.isFavorite = false,
    this.onToggleFavorite,
  });
  final Product product;
  final VoidCallback onTap;
  final bool horizontal;
  final bool isFavorite;
  final VoidCallback? onToggleFavorite;

  static double heightFor(BuildContext context, double width) {
    final font = MediaQuery.textScalerOf(context);
    return (width * .78).clamp(112, 185) +
        41 +
        font.scale(14) * 2.35 +
        font.scale(12) * 1.35 +
        font.scale(16) * 1.6;
  }

  @override
  Widget build(BuildContext context) {
    final stock = product.stock.toLowerCase();
    final soldOut = stock.contains('out of stock');
    final low = stock.contains('low');
    final tint = switch (product.category) {
      'Laundry' => const Color(0xFFECF4F2),
      'Kitchen' => const Color(0xFFF1F6E9),
      'Personal care' => const Color(0xFFE8F6ED),
      _ => const Color(0xFFECF4EF),
    };
    final price = product.prices.isEmpty ? null : product.prices.first;
    return SizedBox(
      width: horizontal ? 166 : null,
      child: Material(
        color: Colors.white,
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(21),
          side: const BorderSide(color: Color(0xFFDFEAE4)),
        ),
        child: InkWell(
          onTap: onTap,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    ColoredBox(
                      color: tint,
                      child: buildProductImage(
                        product: product,
                        fit: BoxFit.cover,
                        iconSize: 48,
                      ),
                    ),
                    if (onToggleFavorite != null)
                      Positioned(
                        right: 0,
                        top: 0,
                        child: IconButton(
                          onPressed: onToggleFavorite,
                          tooltip: isFavorite
                              ? 'Remove from favorites'
                              : 'Add to favorites',
                          icon: AnimatedSwitcher(
                            duration: const Duration(milliseconds: 185),
                            transitionBuilder: (child, a) =>
                                ScaleTransition(scale: a, child: child),
                            child: CircleAvatar(
                              key: ValueKey(isFavorite),
                              radius: 15,
                              backgroundColor: Colors.white,
                              child: Icon(
                                isFavorite
                                    ? Icons.favorite_rounded
                                    : Icons.favorite_border_rounded,
                                color: rrFavoriteRed,
                                size: 18,
                              ),
                            ),
                          ),
                        ),
                      ),
                    if (soldOut || low)
                      Positioned(
                        left: 8,
                        bottom: 8,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: const Color(0xFFFFEFEB),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Text(
                            soldOut ? 'Out of stock' : 'Low stock',
                            style: const TextStyle(
                              fontSize: 10,
                              color: Color(0xFFA02B20),
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 11, 10, 11),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      productTitle(product),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 14.5,
                        height: 1.15,
                        letterSpacing: -.27,
                        fontWeight: FontWeight.w800,
                        color: rrInk,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      product.scent,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: rrMuted,
                        fontSize: 12,
                        height: 1.3,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Expanded(
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            alignment: Alignment.centerLeft,
                            child: Text.rich(
                              TextSpan(
                                style: const TextStyle(
                                  color: rrDeepGreen,
                                  fontSize: 16,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: -.4,
                                ),
                                text: price == null
                                    ? 'See options'
                                    : '₱${price.toStringAsFixed(price % 1 == 0 ? 0 : 2)}',
                                children: [
                                  if (price != null)
                                    TextSpan(
                                      text: ' / ${product.sizes.first}',
                                      style: const TextStyle(
                                        fontSize: 10.5,
                                        color: rrMuted,
                                        fontWeight: FontWeight.w500,
                                        letterSpacing: 0,
                                      ),
                                    ),
                                ],
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 4),
                        Container(
                          width: 31,
                          height: 31,
                          decoration: BoxDecoration(
                            color: soldOut ? rrMint : rrGreen,
                            borderRadius: BorderRadius.circular(11),
                          ),
                          child: Icon(
                            soldOut
                                ? Icons.chevron_right_rounded
                                : Icons.add_rounded,
                            size: 21,
                            color: soldOut ? rrGreen : Colors.white,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class SubscriptionPromo extends StatelessWidget {
  const SubscriptionPromo({
    super.key,
    required this.activePlan,
    required this.onTap,
  });
  final String? activePlan;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => InkWell(
    onTap: onTap,
    borderRadius: BorderRadius.circular(19),
    child: Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(19),
        border: Border.all(color: const Color(0xFFE7EEEB)),
      ),
      child: Row(
        children: [
          const CircleAvatar(
            backgroundColor: rrMint,
            child: Icon(Icons.event_repeat, color: rrGreen),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  activePlan ?? 'Monthly refill plans',
                  style: const TextStyle(fontWeight: FontWeight.w800),
                ),
                Text(
                  activePlan == null
                      ? 'Compare savings and delivery benefits'
                      : 'Your subscription plan',
                  style: const TextStyle(color: rrMuted, fontSize: 12),
                ),
              ],
            ),
          ),
          const Icon(Icons.chevron_right, color: rrGreen),
        ],
      ),
    ),
  );
}

class CartLineTile extends StatelessWidget {
  const CartLineTile({super.key, required this.line, required this.onQuantity});
  final CartLine line;
  final ValueChanged<int> onQuantity;
  @override
  Widget build(BuildContext context) => Container(
    margin: const EdgeInsets.only(top: 11),
    padding: const EdgeInsets.all(11),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(17),
      border: Border.all(color: const Color(0xFFE7EEEB)),
    ),
    child: Row(
      children: [
        Container(
          width: 55,
          height: 60,
          decoration: BoxDecoration(
            color: rrMint,
            borderRadius: BorderRadius.circular(13),
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(13),
            child: buildProductImage(
              product: line.product,
              fit: BoxFit.contain,
              iconSize: 29,
            ),
          ),
        ),
        const SizedBox(width: 11),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                line.product.name,
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                ),
              ),
              Text(
                '${line.scent} · ${line.size} · ${line.borrowBottle ? 'Borrow bottle' : 'Own container'}',
                style: const TextStyle(color: rrMuted, fontSize: 11),
              ),
              const SizedBox(height: 4),
              Text(
                peso(line.total),
                style: const TextStyle(
                  color: rrGreen,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          ),
        ),
        QuantityControl(
          quantity: line.quantity,
          onChange: (updatedQuantity) =>
              onQuantity(updatedQuantity - line.quantity),
        ),
      ],
    ),
  );
}

class QuantityControl extends StatelessWidget {
  const QuantityControl({
    super.key,
    required this.quantity,
    required this.onChange,
  });
  final int quantity;
  final ValueChanged<int> onChange;
  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      IconButton(
        visualDensity: VisualDensity.compact,
        onPressed: () => onChange(quantity - 1),
        icon: Icon(
          quantity == 1 ? Icons.delete_outline : Icons.remove,
          size: 18,
          color: quantity == 1 ? Colors.redAccent : rrGreen,
        ),
      ),
      Text('$quantity', style: const TextStyle(fontWeight: FontWeight.w700)),
      IconButton(
        visualDensity: VisualDensity.compact,
        onPressed: () => onChange(quantity + 1),
        icon: const Icon(Icons.add, size: 18, color: rrGreen),
      ),
    ],
  );
}

class SelectableCard extends StatelessWidget {
  const SelectableCard({
    super.key,
    required this.title,
    required this.subtitle,
    required this.trailing,
    required this.selected,
    required this.icon,
    required this.onTap,
  });
  final String title;
  final String subtitle;
  final String trailing;
  final bool selected;
  final IconData icon;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => Card(
    color: selected ? const Color(0xFFF1FAF5) : Colors.white,
    elevation: 0,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(15),
      side: BorderSide(color: selected ? rrGreen : const Color(0xFFE2ECE6)),
    ),
    child: InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(15),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 12),
        child: Row(
          children: [
            Icon(icon, color: rrGreen),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                  Text(
                    subtitle,
                    style: const TextStyle(color: rrMuted, fontSize: 11),
                  ),
                ],
              ),
            ),
            if (trailing.isNotEmpty)
              Text(
                trailing,
                style: const TextStyle(
                  color: rrGreen,
                  fontWeight: FontWeight.w700,
                ),
              ),
            const SizedBox(width: 8),
            Icon(
              selected
                  ? Icons.radio_button_checked
                  : Icons.radio_button_unchecked,
              color: selected ? rrGreen : rrMuted,
              size: 20,
            ),
          ],
        ),
      ),
    ),
  );
}

class PriceRow extends StatelessWidget {
  const PriceRow({
    super.key,
    required this.label,
    required this.value,
    this.bold = false,
  });
  final String label;
  final String value;
  final bool bold;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 5),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Text(
            label,
            style: TextStyle(
              color: bold ? rrInk : rrMuted,
              fontWeight: bold ? FontWeight.w800 : FontWeight.w400,
            ),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Text(
            value,
            textAlign: TextAlign.end,
            style: TextStyle(
              color: rrInk,
              fontWeight: bold ? FontWeight.w800 : FontWeight.w600,
            ),
          ),
        ),
      ],
    ),
  );
}

class InfoCard extends StatelessWidget {
  const InfoCard({
    super.key,
    this.tone = AlertTone.success,
    required this.icon,
    required this.title,
    required this.message,
  });
  final IconData icon;
  final String title;
  final String message;
  final AlertTone tone;
  @override
  Widget build(BuildContext context) => Container(
    margin: const EdgeInsets.only(top: 11),
    padding: const EdgeInsets.all(14),
    decoration: BoxDecoration(
      color: tone.surface,
      borderRadius: BorderRadius.circular(16),
    ),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, color: tone.ink),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: TextStyle(color: tone.ink, fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 4),
              Text(
                message,
                style: const TextStyle(
                  color: rrMuted,
                  fontSize: 12,
                  height: 1.4,
                ),
              ),
            ],
          ),
        ),
      ],
    ),
  );
}

class PrimaryButton extends StatelessWidget {
  const PrimaryButton({
    super.key,
    required this.label,
    required this.onPressed,
  });
  final String label;
  final VoidCallback onPressed;
  @override
  Widget build(BuildContext context) => SizedBox(
    width: double.infinity,
    child: FilledButton(
      onPressed: onPressed,
      style: FilledButton.styleFrom(
        backgroundColor: rrGreen,
        foregroundColor: Colors.white,
        padding: const EdgeInsets.symmetric(vertical: 15),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
      child: Text(
        label,
        textAlign: TextAlign.center,
        style: const TextStyle(fontWeight: FontWeight.w700),
      ),
    ),
  );
}

class EmptyState extends StatelessWidget {
  final Color iconColor;
  const EmptyState({
    this.iconColor = rrGreen,
    super.key,
    required this.icon,
    required this.title,
    required this.message,
    this.action,
    this.onTap,
  });
  final IconData icon;
  final String title;
  final String message;
  final String? action;
  final VoidCallback? onTap;
  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(32),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          CircleAvatar(
            radius: 34,
            backgroundColor: rrMint,
            child: Icon(icon, size: 34, color: iconColor),
          ),
          const SizedBox(height: 16),
          Text(
            title,
            style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 6),
          Text(
            message,
            textAlign: TextAlign.center,
            style: const TextStyle(color: rrMuted, height: 1.4),
          ),
          if (action != null && onTap != null)
            Padding(
              padding: const EdgeInsets.only(top: 15),
              child: FilledButton(onPressed: onTap, child: Text(action!)),
            ),
        ],
      ),
    ),
  );
}

class BrandMark extends StatelessWidget {
  const BrandMark({super.key});

  @override
  Widget build(BuildContext context) => const FittedBox(
    fit: BoxFit.scaleDown,
    alignment: Alignment.centerLeft,
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        _RoundBrandIcon(size: 36, markSize: 32),
        SizedBox(width: 8),
        Text(
          'RefillRonda',
          style: TextStyle(
            color: rrDeepGreen,
            fontSize: 20,
            fontWeight: FontWeight.w800,
            letterSpacing: -.65,
          ),
        ),
      ],
    ),
  );
}

class BrandHeader extends StatelessWidget {
  const BrandHeader({super.key});
  @override
  Widget build(BuildContext context) => const BrandMark();
}

class _RoundBrandIcon extends StatelessWidget {
  const _RoundBrandIcon({required this.size, required this.markSize});

  final double size;
  final double markSize;

  @override
  Widget build(BuildContext context) => Container(
    width: size,
    height: size,
    padding: EdgeInsets.zero,
    child: SvgPicture.asset(
      'assets/refillronda_mark.svg',
      width: markSize,
      height: markSize,
      fit: BoxFit.contain,
      semanticsLabel: 'RefillRonda bottle sprout mark',
    ),
  );
}

class OrderProgress extends StatelessWidget {
  const OrderProgress({super.key, this.status = 'Placed'});
  final String status;

  int get _stepIndex {
    switch (status.toLowerCase()) {
      case 'confirmed':
        return 1;
      case 'preparing':
        return 2;
      case 'ready for pickup':
      case 'out for delivery':
      case 'delivered':
        return 3;
      default:
        return 0;
    }
  }

  String get _finalLabel {
    switch (status.toLowerCase()) {
      case 'delivered':
        return 'Delivered';
      case 'out for delivery':
        return 'On the way';
      default:
        return 'Ready';
    }
  }

  @override
  Widget build(BuildContext context) {
    if (status.toLowerCase() == 'cancelled') {
      return const Padding(
        padding: EdgeInsets.only(top: 6),
        child: Row(
          children: [
            Icon(Icons.cancel_outlined, size: 16, color: Colors.redAccent),
            SizedBox(width: 6),
            Text(
              'Order cancelled',
              style: TextStyle(
                color: Colors.redAccent,
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      );
    }
    final step = _stepIndex;
    return Row(
      children: [
        ProgressStep(label: 'Placed', done: step >= 0),
        const ProgressConnector(),
        ProgressStep(label: 'Confirmed', done: step >= 1),
        const ProgressConnector(),
        ProgressStep(label: 'Preparing', done: step >= 2),
        const ProgressConnector(),
        ProgressStep(label: _finalLabel, done: step >= 3),
      ],
    );
  }
}

class ProgressStep extends StatelessWidget {
  const ProgressStep({super.key, required this.label, this.done = false});
  final String label;
  final bool done;
  @override
  Widget build(BuildContext context) => Column(
    children: [
      CircleAvatar(
        radius: 8,
        backgroundColor: done ? rrGreen : const Color(0xFFDCE9E1),
        child: done
            ? const Icon(Icons.check, size: 10, color: Colors.white)
            : null,
      ),
      const SizedBox(height: 5),
      Text(label, style: const TextStyle(fontSize: 9, color: rrMuted)),
    ],
  );
}

class ProgressConnector extends StatelessWidget {
  const ProgressConnector({super.key});
  @override
  Widget build(BuildContext context) => const Expanded(
    child: Divider(color: Color(0xFFA9DDC2), thickness: 2, height: 20),
  );
}

Widget buildProductImage({
  required Product product,
  double? width,
  double? height,
  BoxFit fit = BoxFit.contain,
  double iconSize = 42,
}) {
  final image = product.imageAsset;
  if (image != null && image.isNotEmpty) {
    if (image.startsWith('http://') || image.startsWith('https://')) {
      return Image.network(
        image,
        width: width,
        height: height,
        fit: fit,
        errorBuilder: (context, error, stackTrace) =>
            Icon(product.icon, size: iconSize, color: rrGreen),
        loadingBuilder: (context, child, loadingProgress) {
          if (loadingProgress == null) return child;
          return Center(
            child: SizedBox(
              width: 22,
              height: 22,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                color: rrGreen,
                value: loadingProgress.expectedTotalBytes != null
                    ? loadingProgress.cumulativeBytesLoaded /
                          loadingProgress.expectedTotalBytes!
                    : null,
              ),
            ),
          );
        },
      );
    }
    return Image.asset(
      image,
      width: width,
      height: height,
      cacheWidth: 540,
      fit: fit,
      errorBuilder: (context, error, stackTrace) =>
          Icon(product.icon, size: iconSize, color: rrGreen),
    );
  }
  return Icon(product.icon, size: iconSize, color: rrGreen);
}
