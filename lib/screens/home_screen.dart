import 'package:flutter_svg/flutter_svg.dart';

import '../widgets/ronda_ui.dart';

import 'package:flutter/material.dart';

import '../core/app_colors.dart';
import '../models/product.dart';
import '../models/refill_order.dart';
import '../widgets/common_widgets.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({
    super.key,
    required this.onBrowse,
    this.displayName = '',
    this.rewardPoints = 0,
    this.onRonda,
    required this.onCart,
    required this.onProduct,
    required this.cartCount,
    required this.subscription,
    required this.onSubscribe,
    required this.productList,
    this.onCategoryTap,
    this.favoriteIds = const {},
    this.onToggleFavorite,
    this.activeOrderUpdates = const [],
    this.onNotificationsTap,
    this.unreadCount,
  });
  final VoidCallback onBrowse;
  final VoidCallback onCart;
  final ValueChanged<Product> onProduct;
  final int cartCount;
  final String? subscription;
  final VoidCallback onSubscribe;
  final List<Product> productList;
  final ValueChanged<String>? onCategoryTap;
  final Set<String> favoriteIds;
  final ValueChanged<Product>? onToggleFavorite;
  final List<RefillOrder> activeOrderUpdates;
  final VoidCallback? onNotificationsTap;
  final int? unreadCount;

  final String displayName;
  final int rewardPoints;
  final VoidCallback? onRonda;

  String _greeting() {
    final hour = DateTime.now().hour;
    final period = hour < 12
        ? 'morning'
        : hour < 18
        ? 'afternoon'
        : 'evening';
    final first = displayName.trim();
    return 'Good $period${first.isEmpty ? '' : ', $first'}';
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) => _content(context, constraints.maxWidth),
  );

  Widget _content(BuildContext context, double width) {
    final badgeCount = unreadCount ?? activeOrderUpdates.length;
    final names = <String>{};
    final picks = productList
        .where(
          (p) =>
              !p.stock.toLowerCase().contains('out of stock') &&
              names.add(productTitle(p)),
        )
        .take(8)
        .toList();
    final categories = productList
        .map((p) => p.category)
        .where((c) => c.trim().isNotEmpty)
        .toSet();
    final shortcuts = [
      'Laundry',
      'Kitchen',
      'Personal care',
      ...categories.where(
        (c) => !['Laundry', 'Kitchen', 'Personal care'].contains(c),
      ),
    ].where(categories.contains).take(3).toList();
    final gutter = width < 360 ? 16.0 : 20.0;
    final tileWidth = ((width - gutter * 2 - 12) / 2).clamp(138.0, 205.0);
    return CustomScrollView(
      key: const PageStorageKey('refill-home'),
      slivers: [
        SliverAppBar(
          pinned: true,
          automaticallyImplyLeading: false,
          titleSpacing: gutter,
          toolbarHeight: 64,
          title: const BrandMark(),
          actions: [
            IconButton(
              onPressed: onNotificationsTap,
              tooltip: 'Order updates',
              icon: Badge(
                isLabelVisible: badgeCount > 0,
                label: Text('$badgeCount'),
                child: const Icon(Icons.notifications_none_rounded),
              ),
            ),
            IconButton(
              onPressed: onSubscribe,
              tooltip: 'Subscription plans',
              icon: const Icon(Icons.calendar_month_outlined),
            ),
            BagAction(count: cartCount, onTap: onCart),
            SizedBox(width: gutter - 5),
          ],
        ),
        SliverPadding(
          padding: EdgeInsets.fromLTRB(gutter, 8, gutter, 0),
          sliver: SliverList.list(
            children: [
              _ShopBanner(greeting: _greeting(), onBrowse: onBrowse),
              if (activeOrderUpdates.isNotEmpty)
                _UpdateStrip(
                  order: activeOrderUpdates.first,
                  onTap: onNotificationsTap,
                )
              else if (onRonda != null)
                Material(
                  color: Colors.transparent,
                  child: InkWell(
                    onTap: onRonda,
                    borderRadius: BorderRadius.circular(16),
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(4, 15, 2, 10),
                      child: Row(
                        children: [
                          const Icon(
                            Icons.stars_rounded,
                            color: rrGreen,
                            size: 21,
                          ),
                          const SizedBox(width: 7),
                          Expanded(
                            child: Text(
                              '$rewardPoints Ronda points',
                              style: const TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w700,
                                color: rrDeepGreen,
                              ),
                            ),
                          ),
                          const Text(
                            'My rewards',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: rrGreen,
                            ),
                          ),
                          const Icon(
                            Icons.chevron_right_rounded,
                            size: 18,
                            color: rrGreen,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              const Divider(height: 12),
              const SizedBox(height: 13),
              const RondaSectionTitle('Shop by category'),
              const SizedBox(height: 16),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  for (final category in [...shortcuts, 'All refills'])
                    Expanded(
                      child: CategoryTile(
                        label: category,
                        icon: categoryIcon(category),
                        onTap: category == 'All refills'
                            ? onBrowse
                            : () => onCategoryTap?.call(category),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 19),
              RondaSectionTitle(
                'Everyday picks',
                action: 'See all',
                onTap: onBrowse,
              ),
              const SizedBox(height: 8),
            ],
          ),
        ),
        if (picks.isEmpty)
          const SliverToBoxAdapter(
            child: Padding(
              padding: EdgeInsets.all(24),
              child: Text(
                'No refills are available right now.',
                textAlign: TextAlign.center,
              ),
            ),
          )
        else
          SliverToBoxAdapter(
            child: SizedBox(
              height: ProductCard.heightFor(context, tileWidth),
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                padding: EdgeInsets.symmetric(horizontal: gutter),
                itemCount: picks.length,
                separatorBuilder: (_, _) => const SizedBox(width: 12),
                itemBuilder: (_, i) {
                  final p = picks[i];
                  return SizedBox(
                    width: tileWidth,
                    child: ProductCard(
                      product: p,
                      onTap: () => onProduct(p),
                      isFavorite: favoriteIds.contains(p.id),
                      onToggleFavorite: onToggleFavorite == null
                          ? null
                          : () => onToggleFavorite!(p),
                    ),
                  );
                },
              ),
            ),
          ),
        SliverToBoxAdapter(
          child: Padding(
            padding: EdgeInsets.fromLTRB(gutter, 22, gutter, 24),
            child: SubscriptionPromo(
              activePlan: subscription,
              onTap: onSubscribe,
            ),
          ),
        ),
      ],
    );
  }
}

class _ShopBanner extends StatelessWidget {
  const _ShopBanner({required this.greeting, required this.onBrowse});
  final String greeting;
  final VoidCallback onBrowse;
  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(26),
      boxShadow: const [
        BoxShadow(
          color: Color(0x1C055B4C),
          blurRadius: 18,
          offset: Offset(0, 7),
        ),
      ],
    ),
    child: ClipRRect(
      borderRadius: BorderRadius.circular(26),
      child: DecoratedBox(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.bottomLeft,
            end: Alignment.topRight,
            colors: [Color(0xFF044D43), rrGreen, Color(0xFF148672)],
          ),
        ),
        child: CustomPaint(
          painter: const RondaBackdrop(),
          child: LayoutBuilder(
            builder: (context, box) {
              final compact = box.maxWidth < 320;
              return Stack(
                alignment: Alignment.centerLeft,
                children: [
                  Positioned(
                    right: 0,
                    top: 0,
                    bottom: 0,
                    width: box.maxWidth * .5,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 5),
                      child: SvgPicture.asset(
                        'assets/refill_pair.svg',
                        fit: BoxFit.contain,
                        alignment: Alignment.centerRight,
                        excludeFromSemantics: true,
                      ),
                    ),
                  ),
                  Padding(
                    padding: EdgeInsets.fromLTRB(
                      compact ? 16 : 21,
                      21,
                      box.maxWidth * .49,
                      21,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          greeting,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: Color(0xFFCCF4DF),
                            fontWeight: FontWeight.w500,
                            fontSize: 13,
                          ),
                        ),
                        const SizedBox(height: 8),
                        FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: Alignment.centerLeft,
                          child: Text(
                            'Refill your\nessentials',
                            style: TextStyle(
                              fontSize: compact ? 27 : 31,
                              fontWeight: FontWeight.w800,
                              height: 1.03,
                              letterSpacing: -1,
                              color: Colors.white,
                            ),
                          ),
                        ),
                        const SizedBox(height: 18),
                        FilledButton(
                          onPressed: onBrowse,
                          style: FilledButton.styleFrom(
                            foregroundColor: rrDeepGreen,
                            backgroundColor: Colors.white,
                            minimumSize: const Size(0, 40),
                            padding: EdgeInsets.symmetric(
                              horizontal: compact ? 12 : 16,
                            ),
                            shape: const StadiumBorder(),
                          ),
                          child: const FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  'Shop refills',
                                  style: TextStyle(
                                    fontWeight: FontWeight.w800,
                                    fontSize: 13,
                                  ),
                                ),
                                SizedBox(width: 8),
                                Icon(Icons.arrow_forward_rounded, size: 17),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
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

class _UpdateStrip extends StatelessWidget {
  const _UpdateStrip({required this.order, required this.onTap});
  final RefillOrder order;
  final VoidCallback? onTap;
  @override
  Widget build(BuildContext context) => ListTile(
    contentPadding: EdgeInsets.zero,
    onTap: onTap,
    leading: CircleAvatar(
      backgroundColor: AlertTone.forOrder(order.status).surface,
      child: Icon(
        Icons.local_shipping_outlined,
        color: AlertTone.forOrder(order.status).ink,
      ),
    ),
    title: Text(
      order.status,
      style: TextStyle(
        color: AlertTone.forOrder(order.status).ink,
        fontWeight: FontWeight.w700,
      ),
    ),
    subtitle: Text('${order.id} · ${order.schedule}'),
    trailing: const Icon(Icons.chevron_right_rounded),
  );
}
