import 'product.dart';

typedef InventoryItem = ({
  String id,
  Map<String, dynamic> data,
  Product product,
});

/// Resolve defaults first, then product families, then individual overrides.
/// An archived variant must stay hidden even when its parent arrives later.
class ProductInventory {
  ProductInventory._(this.active, this.archived);

  final List<InventoryItem> active;
  final List<InventoryItem> archived;

  factory ProductInventory.fromRecords(
    Map<String, Map<String, dynamic>> records,
  ) {
    // Each numbered document already represents one variant. Adding the
    // built-in families here would duplicate stock and revive archived scents.
    if (records.keys.any((id) => id.startsWith('PROD-'))) {
      final active = <InventoryItem>[], archived = <InventoryItem>[];
      for (final MapEntry(key: id, value: data) in records.entries) {
        final item = (id: id, data: data, product: Product.fromMap(id, data));
        (data['isActive'] == false ? archived : active).add(item);
      }
      return ProductInventory._(active, archived);
    }
    final catalog = {
      for (final p in expandProductVarieties(products)) p.id: p.toMap(),
    };
    final hidden = <String, Map<String, dynamic>>{};
    final variants = <String, Map<String, dynamic>>{};
    final hiddenFamilies = <String>{};

    for (final entry in records.entries) {
      final id = entry.key;
      final data = {...entry.value};
      if (data['stockLabel'] == null && data['stock'] is String) {
        data['stockLabel'] = data['stock'];
      }
      final product = Product.fromMap(id, data);
      if (product.varieties.length <= 1) {
        variants[id] = data;
        continue;
      }
      final expanded = expandProductVarieties([product]);
      if (data['isActive'] == false) {
        hidden[id] = data;
        hiddenFamilies.addAll(expanded.map((p) => p.id));
      } else {
        for (final variant in expanded) {
          catalog[variant.id] = variant.toMap();
        }
      }
    }
    for (final entry in variants.entries) {
      final id = entry.key;
      final data = {...?catalog[id], ...entry.value};
      if (data['isActive'] == false) {
        hidden[id] = data;
        catalog.remove(id);
      } else {
        catalog[id] = data;
      }
    }
    catalog.removeWhere((id, _) => hiddenFamilies.contains(id));

    List<InventoryItem> items(Map<String, Map<String, dynamic>> source) => [
      for (final e in source.entries)
        (id: e.key, data: e.value, product: Product.fromMap(e.key, e.value)),
    ];
    return ProductInventory._(items(catalog), items(hidden));
  }
}
