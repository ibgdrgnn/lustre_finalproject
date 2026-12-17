import 'package:flutter/material.dart';

import '../core/app_colors.dart';
import '../models/product.dart';
import '../widgets/common_widgets.dart';

class CatalogScreen extends StatefulWidget {
  const CatalogScreen({
    super.key,
    required this.onProduct,
    required this.onCart,
    required this.cartCount,
    required this.productList,
    this.selectedCategory = 'All',
    this.onCategoryChanged,
    this.favoriteIds = const {},
    this.onToggleFavorite,
  });
  final ValueChanged<Product> onProduct;
  final VoidCallback onCart;
  final int cartCount;
  final List<Product> productList;
  final String selectedCategory;
  final ValueChanged<String>? onCategoryChanged;
  final Set<String> favoriteIds;
  final ValueChanged<Product>? onToggleFavorite;
  @override
  State<CatalogScreen> createState() => _CatalogScreenState();
}

class _CatalogScreenState extends State<CatalogScreen> {
  late String _category = widget.selectedCategory;
  String _query = '';
  final _search = TextEditingController();

  @override
  void didUpdateWidget(covariant CatalogScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.selectedCategory != oldWidget.selectedCategory) {
      _category = widget.selectedCategory;
    }
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  String _sort = 'Featured';
  static const _sorts = [
    'Featured',
    'Price, low to high',
    'Price, high to low',
    'Product name',
  ];

  void _select(String category) {
    setState(() => _category = category);
    widget.onCategoryChanged?.call(category);
  }

  Future<void> _chooseSort() async {
    final selection = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          padding: const EdgeInsets.fromLTRB(12, 0, 12, 16),
          children: [
            const Padding(
              padding: EdgeInsets.fromLTRB(16, 0, 16, 12),
              child: Text(
                'Sort refills',
                style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800),
              ),
            ),
            for (final key in _sorts)
              ListTile(
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                ),
                selected: _sort == key,
                selectedTileColor: rrMint,
                title: Text(key),
                trailing: Icon(
                  _sort == key
                      ? Icons.check_circle_rounded
                      : Icons.radio_button_off_rounded,
                  color: _sort == key ? rrGreen : rrMuted,
                ),
                onTap: () => Navigator.pop(ctx, key),
              ),
          ],
        ),
      ),
    );
    if (mounted && selection != null) setState(() => _sort = selection);
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) => _content(context, constraints.maxWidth),
  );

  Widget _content(BuildContext context, double width) {
    final categories = <String>{
      'All',
      'Favorites',
      ...widget.productList
          .map((p) => p.category)
          .where((c) => c.trim().isNotEmpty),
    };
    if (!categories.contains(_category)) categories.add(_category);
    final keywords = _query.trim().toLowerCase().split(RegExp(r'\s+'));
    final filtered = widget.productList.where((p) {
      final matches =
          _category == 'All' ||
          (_category == 'Favorites'
              ? widget.favoriteIds.contains(p.id)
              : _category == p.category);
      final words =
          '${p.id} ${p.name} ${p.category} ${p.scent} ${p.varieties.join(' ')}'
              .toLowerCase();
      return matches && keywords.every(words.contains);
    }).toList();
    double price(Product p) => p.prices.isEmpty ? 0 : p.prices.first;
    // Feature one scent per product before showing the rest of the range.
    if (_sort == _sorts.first && _category == 'All' && _query.trim().isEmpty) {
      final titles = <String>{};
      final featured = <Product>[];
      final otherScents = <Product>[];
      for (final product in filtered) {
        (titles.add(productTitle(product)) ? featured : otherScents).add(
          product,
        );
      }
      filtered
        ..clear()
        ..addAll(featured)
        ..addAll(otherScents);
    }
    if (_sort == _sorts[1])
      filtered.sort((a, b) => price(a).compareTo(price(b)));
    if (_sort == _sorts[2])
      filtered.sort((a, b) => price(b).compareTo(price(a)));
    if (_sort == _sorts[3])
      filtered.sort(
        (a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()),
      );
    final gutter = width < 360 ? 16.0 : 20.0;
    final columns = ((width - 2 * gutter + 12) / 150).floor().clamp(
      width < 305 ? 1 : 2,
      6,
    );
    final tileWidth = (width - 2 * gutter - (columns - 1) * 12) / columns;

    return CustomScrollView(
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      slivers: [
        SliverAppBar(
          titleSpacing: gutter,
          toolbarHeight: 64,
          automaticallyImplyLeading: false,
          pinned: true,
          title: const Text(
            'Browse refills',
            style: TextStyle(
              fontWeight: FontWeight.w800,
              fontSize: 25,
              letterSpacing: -.8,
            ),
          ),
          actions: [
            BagAction(count: widget.cartCount, onTap: widget.onCart),
            SizedBox(width: gutter - 5),
          ],
        ),
        SliverToBoxAdapter(
          child: Padding(
            padding: EdgeInsets.fromLTRB(gutter, 6, gutter, 14),
            child: TextField(
              controller: _search,
              onChanged: (value) => setState(() => _query = value),
              textInputAction: TextInputAction.search,
              decoration: InputDecoration(
                hintText: 'Search products or scents',
                prefixIcon: const Icon(Icons.search_rounded, color: rrGreen),
                suffixIcon: _query.isEmpty
                    ? null
                    : IconButton(
                        tooltip: 'Clear search',
                        onPressed: () {
                          _search.clear();
                          setState(() => _query = '');
                        },
                        icon: const Icon(Icons.close_rounded),
                      ),
              ),
            ),
          ),
        ),
        SliverToBoxAdapter(
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: EdgeInsets.symmetric(horizontal: gutter),
            child: Row(
              children: [
                for (final category in categories)
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: ChoiceChip(
                      avatar: Icon(
                        categoryIcon(category),
                        size: 16,
                        color: _category == category
                            ? Colors.white
                            : category == 'Favorites'
                            ? rrFavoriteRed
                            : rrDeepGreen,
                      ),
                      label: Text(category),
                      selected: category == _category,
                      showCheckmark: false,
                      selectedColor: rrGreen,
                      backgroundColor: Colors.white,
                      labelStyle: Theme.of(context).textTheme.labelLarge!
                          .copyWith(
                            color: _category == category ? Colors.white : rrInk,
                            fontWeight: FontWeight.w600,
                            fontSize: 13,
                          ),
                      side: BorderSide(
                        color: category == _category
                            ? rrGreen
                            : const Color(0xFFDBE9E2),
                      ),
                      padding: const EdgeInsets.fromLTRB(9, 8, 6, 8),
                      materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      onSelected: (_) => _select(category),
                    ),
                  ),
              ],
            ),
          ),
        ),
        SliverToBoxAdapter(
          child: Padding(
            padding: EdgeInsets.fromLTRB(gutter, 7, gutter, 5),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    '${filtered.length} ${filtered.length == 1 ? 'refill' : 'refills'}',
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                Expanded(
                  child: TextButton.icon(
                    onPressed: _chooseSort,
                    icon: const Icon(Icons.swap_vert_rounded, size: 18),
                    label: Text(
                      _sort == 'Featured' ? 'Sort by' : _sort,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 13),
                    ),
                    style: TextButton.styleFrom(
                      padding: EdgeInsets.zero,
                      alignment: Alignment.centerRight,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        if (filtered.isEmpty)
          SliverToBoxAdapter(
            child: EmptyState(
              iconColor: _category == 'Favorites' ? rrFavoriteRed : rrGreen,
              icon: _category == 'Favorites'
                  ? Icons.favorite_outline
                  : Icons.search_off_rounded,
              title: _category == 'Favorites' && _query.isEmpty
                  ? 'No favorites yet'
                  : 'No matching refills',
              message: _category == 'Favorites' && _query.isEmpty
                  ? 'Tap a heart to save a refill here.'
                  : 'Try a different product, scent or category.',
              action: 'Browse all',
              onTap: () {
                _search.clear();
                _query = '';
                _select('All');
              },
            ),
          )
        else
          SliverPadding(
            padding: EdgeInsets.fromLTRB(gutter, 0, gutter, 24),
            sliver: SliverGrid.builder(
              gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: columns,
                mainAxisExtent: ProductCard.heightFor(context, tileWidth),
                mainAxisSpacing: 14,
                crossAxisSpacing: 12,
              ),
              itemCount: filtered.length,
              itemBuilder: (context, index) {
                final p = filtered[index];
                return ProductCard(
                  key: ValueKey(p.id),
                  product: p,
                  onTap: () => widget.onProduct(p),
                  isFavorite: widget.favoriteIds.contains(p.id),
                  onToggleFavorite: widget.onToggleFavorite == null
                      ? null
                      : () => widget.onToggleFavorite!(p),
                );
              },
            ),
          ),
      ],
    );
  }
}
