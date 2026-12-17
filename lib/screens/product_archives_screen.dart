import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

import '../core/app_colors.dart';
import '../models/product_inventory.dart';
import '../services/admin_repository.dart';
import '../widgets/common_widgets.dart';

class ProductArchivesScreen extends StatefulWidget {
  const ProductArchivesScreen({super.key, required this.repository});
  final AdminRepository repository;

  @override
  State<ProductArchivesScreen> createState() => _ProductArchivesScreenState();
}

class _ProductArchivesScreenState extends State<ProductArchivesScreen> {
  late final _products = widget.repository.watchProducts();
  final _search = TextEditingController();
  final _restoring = <String>{};

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  DateTime? _archivedAt(InventoryItem item) {
    final stamp = item.data['archivedAt'] ?? item.data['updatedAt'];
    return stamp is Timestamp ? stamp.toDate().toLocal() : null;
  }

  Future<void> _restore(InventoryItem item) async {
    if (_restoring.contains(item.id)) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        scrollable: true,
        icon: const Icon(Icons.unarchive_outlined, color: rrGreen),
        title: const Text('Restore product?'),
        content: Text(
          '“${item.product.name}” will appear in Products and the customer catalog again. Its stock status and prices will stay the same.',
        ),
        actions: [
          TextButton.icon(
            onPressed: () => Navigator.pop(ctx, false),
            icon: const Icon(Icons.close_rounded, size: 18),
            label: const Text('Cancel'),
          ),
          FilledButton.icon(
            onPressed: () => Navigator.pop(ctx, true),
            icon: const Icon(Icons.unarchive_outlined, size: 18),
            label: const Text('Restore product'),
          ),
        ],
      ),
    );
    if (!mounted || confirmed != true) return;
    setState(() => _restoring.add(item.id));
    try {
      await widget.repository.setProductArchived(item, archived: false);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: rrDeepGreen,
            content: Text('${item.product.name} restored to Products.'),
          ),
        );
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            backgroundColor: rrAlertRed,
            content: Text('Could not restore this product. Please try again.'),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _restoring.remove(item.id));
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: rrCanvas,
    appBar: AppBar(title: const Text('Archives')),
    body: SafeArea(
      child: StreamBuilder(
        stream: _products,
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return const Center(
              child: Text('Could not load archived products.'),
            );
          }
          if (!snapshot.hasData)
            return const Center(child: CircularProgressIndicator());
          final items = ProductInventory.fromRecords({
            for (final doc in snapshot.data!) doc.id: doc.data(),
          }).archived;
          items.sort(
            (a, b) => (_archivedAt(b)?.millisecondsSinceEpoch ?? 0).compareTo(
              _archivedAt(a)?.millisecondsSinceEpoch ?? 0,
            ),
          );
          final query = _search.text.trim().toLowerCase();
          final results = items
              .where(
                (item) => [
                  item.product.name,
                  item.product.category,
                  item.product.scent,
                  item.id,
                ].any((value) => value.toLowerCase().contains(query)),
              )
              .toList();
          return ListView.builder(
            padding: const EdgeInsets.fromLTRB(18, 12, 18, 24),
            itemCount: results.length + 1,
            itemBuilder: (context, index) {
              if (index == 0) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Icon(
                          Icons.archive_outlined,
                          color: rrAlertAmber,
                          size: 22,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'Archived products (${items.length})',
                            style: const TextStyle(
                              color: rrInk,
                              fontSize: 18,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    const Text(
                      'Hidden from the customer catalog.',
                      style: TextStyle(color: rrMuted),
                    ),
                    const SizedBox(height: 16),
                    if (items.isNotEmpty)
                      TextField(
                        controller: _search,
                        onChanged: (_) => setState(() {}),
                        decoration: InputDecoration(
                          hintText: 'Search products or scents',
                          prefixIcon: const Icon(Icons.search),
                          suffixIcon: _search.text.isEmpty
                              ? null
                              : IconButton(
                                  tooltip: 'Clear search',
                                  icon: const Icon(Icons.close),
                                  onPressed: () => setState(_search.clear),
                                ),
                        ),
                      ),
                    const SizedBox(height: 12),
                    if (results.isEmpty)
                      Center(
                        child: Padding(
                          padding: const EdgeInsets.symmetric(vertical: 36),
                          child: Text(
                            items.isEmpty
                                ? 'No archived products'
                                : 'No matching products',
                            style: const TextStyle(color: rrMuted),
                          ),
                        ),
                      ),
                  ],
                );
              }
              final item = results[index - 1];
              final product = item.product;
              final date = _archivedAt(item);
              final busy = _restoring.contains(item.id);
              return Card(
                key: ValueKey(item.id),
                margin: const EdgeInsets.only(bottom: 12),
                color: Colors.white,
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          ClipRRect(
                            borderRadius: BorderRadius.circular(12),
                            child: SizedBox.square(
                              dimension: 56,
                              child: buildProductImage(
                                product: product,
                                iconSize: 30,
                                fit: BoxFit.contain,
                              ),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  product.name,
                                  style: const TextStyle(
                                    fontSize: 15,
                                    fontWeight: FontWeight.w800,
                                    color: rrInk,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  [
                                    if (item.id.startsWith('PROD-')) item.id,
                                    product.category,
                                    if (product.scent.isNotEmpty &&
                                        !product.name.endsWith(product.scent))
                                      product.scent,
                                  ].join(' · '),
                                  style: const TextStyle(
                                    color: rrMuted,
                                    fontSize: 13,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const Divider(height: 22),
                      Wrap(
                        spacing: 10,
                        runSpacing: 6,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          OutlinedButton.icon(
                            onPressed: busy ? null : () => _restore(item),
                            icon: busy
                                ? const SizedBox.square(
                                    dimension: 16,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                    ),
                                  )
                                : const Icon(
                                    Icons.unarchive_outlined,
                                    size: 18,
                                  ),
                            label: Text(busy ? 'Restoring…' : 'Restore'),
                          ),
                          if (date != null)
                            Text(
                              MaterialLocalizations.of(context)
                                  .formatMediumDate(date),
                              style: const TextStyle(
                                fontSize: 12,
                                color: rrMuted,
                              ),
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
              );
            },
          );
        },
      ),
    ),
  );
}
