import 'package:flutter/material.dart';

import '../core/app_colors.dart';
import '../core/formatters.dart';
import '../models/product.dart';
import '../widgets/common_widgets.dart';
import '../widgets/shopping_widgets.dart';

class ProductSheet extends StatefulWidget {
  const ProductSheet({
    super.key,
    required this.product,
    required this.onAdd,
    this.isFavorite = false,
    this.onToggleFavorite,
  });
  final Product product;
  final void Function(String, String, double, bool, int) onAdd;
  final bool isFavorite;
  final VoidCallback? onToggleFavorite;
  @override
  State<ProductSheet> createState() => _ProductSheetState();
}

class _ProductSheetState extends State<ProductSheet> {
  int _sizeIndex = 0;
  int _quantity = 1;
  bool _borrow = false;
  bool _adding = false;
  bool _added = false;
  late bool _favorite = widget.isFavorite;

  Future<void> _addToBag() async {
    if (_adding || _added) return;
    setState(() => _adding = true);
    final product = widget.product;
    widget.onAdd(
      product.scent,
      product.sizes[_sizeIndex],
      product.prices[_sizeIndex],
      _borrow,
      _quantity,
    );
    if (!mounted) return;
    await Future<void>.delayed(const Duration(milliseconds: 180));
    if (!mounted) return;
    setState(() {
      _adding = false;
      _added = true;
    });
    await Future<void>.delayed(const Duration(milliseconds: 650));
    if (mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final product = widget.product;
    final bottom = MediaQuery.of(context).viewInsets.bottom;
    return Padding(
      padding: EdgeInsets.only(bottom: bottom),
      child: Container(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * .91,
        ),
        child: Material(
          color: Colors.white,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
          clipBehavior: Clip.antiAlias,
          child: SafeArea(
            top: false,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const SizedBox(height: 10),
                Container(
                  height: 4,
                  width: 38,
                  decoration: BoxDecoration(
                    color: const Color(0xFFD4E5DD),
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 2, 8, 0),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          product.category.toUpperCase(),
                          style: const TextStyle(
                            fontWeight: FontWeight.w800,
                            color: rrGreen,
                            fontSize: 11,
                            letterSpacing: 1.6,
                          ),
                        ),
                      ),
                      if (widget.onToggleFavorite != null)
                        IconButton(
                          tooltip: _favorite
                              ? 'Remove from favorites'
                              : 'Add to favorites',
                          onPressed: () {
                            setState(() => _favorite = !_favorite);
                            widget.onToggleFavorite!();
                          },
                          icon: Icon(
                            _favorite
                                ? Icons.favorite_rounded
                                : Icons.favorite_border_rounded,
                            color: rrFavoriteRed,
                          ),
                        ),
                      IconButton(
                        tooltip: 'Close',
                        onPressed: () => Navigator.pop(context),
                        icon: const Icon(Icons.close_rounded),
                      ),
                    ],
                  ),
                ),
                Flexible(
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(20, 0, 20, 14),
                    children: [
                      DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: const LinearGradient(
                            colors: [
                              rrMint,
                              Colors.white,
                              Colors.white,
                              rrMint,
                            ],
                            stops: [0, .29, .71, 1],
                          ),
                          borderRadius: BorderRadius.circular(24),
                        ),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(vertical: 4),
                          child: buildProductImage(
                            product: product,
                            width: double.infinity,
                            height: (MediaQuery.sizeOf(context).height * .23)
                                .clamp(132.0, 216.0),
                            fit: BoxFit.contain,
                            iconSize: 74,
                          ),
                        ),
                      ),
                      const SizedBox(height: 14),
                      Text(
                        refillName(product),
                        style: const TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 25,
                          letterSpacing: -.8,
                          color: rrInk,
                          height: 1.12,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 14,
                        runSpacing: 5,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Text(
                            product.scent,
                            style: const TextStyle(
                              color: rrGreen,
                              fontWeight: FontWeight.w700,
                              fontSize: 15,
                            ),
                          ),
                          Text(
                            product.stock,
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color:
                                  product.stock.toLowerCase().contains(
                                    'out of stock',
                                  )
                                  ? Colors.red.shade800
                                  : product.stock.toLowerCase().contains('low')
                                  ? AlertTone.danger.ink
                                  : rrMuted,
                            ),
                          ),
                        ],
                      ),
                      if (product.description.isNotEmpty) ...[
                        const SizedBox(height: 9),
                        Text(
                          product.description,
                          style: const TextStyle(
                            height: 1.45,
                            color: rrMuted,
                            fontSize: 13,
                          ),
                        ),
                      ],
                      const SizedBox(height: 20),
                      const Text(
                        'Refill size',
                        style: TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 16,
                        ),
                      ),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          for (
                            var i = 0;
                            i < product.sizes.length &&
                                i < product.prices.length;
                            i++
                          ) ...[
                            if (i > 0) const SizedBox(width: 8),
                            Expanded(
                              child: _SizeChoice(
                                size: product.sizes[i],
                                price: peso(product.prices[i]),
                                selected: i == _sizeIndex,
                                onTap: () => setState(() => _sizeIndex = i),
                              ),
                            ),
                          ],
                        ],
                      ),
                      const SizedBox(height: 18),
                      const Text(
                        'Container',
                        style: TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 16,
                        ),
                      ),
                      const SizedBox(height: 6),
                      RadioGroup<bool>(
                        groupValue: _borrow,
                        onChanged: (value) =>
                            setState(() => _borrow = value ?? false),
                        child: Column(
                          children: [
                            for (final borrow in [false, true])
                              RadioListTile<bool>(
                                value: borrow,
                                dense: true,
                                activeColor: rrGreen,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(16),
                                ),
                                selected: _borrow == borrow,
                                selectedTileColor: rrMint,
                                contentPadding: const EdgeInsets.only(right: 8),
                                title: Text(
                                  borrow
                                      ? 'Borrow a bottle'
                                      : 'Bring my own container',
                                  style: const TextStyle(
                                    color: rrInk,
                                    fontWeight: FontWeight.w700,
                                    fontSize: 14,
                                  ),
                                ),
                                subtitle: Text(
                                  borrow
                                      ? '₱50 refundable deposit per bottle'
                                      : 'No deposit',
                                  style: const TextStyle(
                                    color: rrMuted,
                                    fontSize: 12,
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          const Expanded(
                            child: Text(
                              'Quantity',
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                          DecoratedBox(
                            decoration: BoxDecoration(
                              color: rrCanvas,
                              borderRadius: BorderRadius.circular(30),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                IconButton(
                                  tooltip: 'Decrease quantity',
                                  onPressed: _quantity > 1
                                      ? () => setState(() => _quantity--)
                                      : null,
                                  icon: const Icon(
                                    Icons.remove_rounded,
                                    size: 20,
                                  ),
                                ),
                                Text(
                                  '$_quantity',
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                                IconButton(
                                  tooltip: 'Increase quantity',
                                  onPressed: () => setState(() => _quantity++),
                                  icon: const Icon(
                                    Icons.add_rounded,
                                    color: rrGreen,
                                    size: 20,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                SafeArea(
                  top: false,
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(20, 8, 20, 14),
                    child: SizedBox(
                      width: double.infinity,
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 220),
                        curve: Curves.easeOut,
                        child: FilledButton.icon(
                          onPressed:
                              _adding ||
                                  _added ||
                                  product.stock.toLowerCase().contains(
                                    'out of stock',
                                  )
                              ? null
                              : _addToBag,
                          style: FilledButton.styleFrom(
                            backgroundColor: rrGreen,
                            disabledBackgroundColor: _added || _adding
                                ? rrDeepGreen
                                : null,
                            disabledForegroundColor: _added || _adding
                                ? Colors.white
                                : null,
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(vertical: 15),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14),
                            ),
                          ),
                          icon: AnimatedSwitcher(
                            duration: const Duration(milliseconds: 220),
                            transitionBuilder: (child, animation) =>
                                ScaleTransition(scale: animation, child: child),
                            child: _added
                                ? const Icon(
                                    Icons.check_circle,
                                    key: ValueKey('added'),
                                  )
                                : _adding
                                ? const SizedBox(
                                    key: ValueKey('adding'),
                                    width: 18,
                                    height: 18,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      color: Colors.white,
                                    ),
                                  )
                                : const Icon(
                                    Icons.shopping_bag_outlined,
                                    key: ValueKey('add'),
                                  ),
                          ),
                          label: AnimatedSwitcher(
                            duration: const Duration(milliseconds: 220),
                            child: Text(
                              product.stock.toLowerCase().contains(
                                    'out of stock',
                                  )
                                  ? 'Out of stock'
                                  : _added
                                  ? 'Added to bag'
                                  : 'Add to bag · ${peso(product.prices[_sizeIndex] * _quantity + (_borrow ? 50 * _quantity : 0))}',
                              key: ValueKey(
                                _added ? 'added-label' : 'add-label',
                              ),
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _SizeChoice extends StatelessWidget {
  const _SizeChoice({
    required this.size,
    required this.price,
    required this.selected,
    required this.onTap,
  });
  final String size;
  final String price;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    selected: selected,
    button: true,
    child: Material(
      color: selected ? rrDeepGreen : rrCanvas,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(
          color: selected ? rrDeepGreen : const Color(0xFFDDEBE4),
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 11),
          child: Column(
            children: [
              Text(
                size,
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: selected ? Colors.white : rrInk,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                price,
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: selected ? rrMint : rrGreen,
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}
