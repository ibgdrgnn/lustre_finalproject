import 'product.dart';

class CartLine {
  CartLine({
    required this.key,
    required this.product,
    required this.scent,
    required this.size,
    required this.unitPrice,
    required this.borrowBottle,
    this.quantity = 1,
  });
  final String key;
  final Product product;
  final String scent;
  final String size;
  final double unitPrice;
  final bool borrowBottle;
  int quantity;
  double get total => unitPrice * quantity;
  int get deposit => borrowBottle ? 50 * quantity : 0;

  Map<String, dynamic> toMap() => {
    'productId': product.id,
    'productName': product.name,
    'category': product.category,
    'scent': scent,
    'size': size,
    'unitPrice': unitPrice,
    'quantity': quantity,
    'borrowBottle': borrowBottle,
    'deposit': deposit,
    'imageUrl': product.imageUrl,
  };

  factory CartLine.fromMap(Map<String, dynamic> data) {
    final product = Product.fromMap(data['productId'] as String? ?? 'item', {
      'name': data['productName'],
      'category': data['category'],
      'scent': data['scent'],
      'prices': [data['unitPrice'] ?? 0],
      'imageUrl': data['imageUrl'],
    });
    return CartLine(
      key:
          '${product.id}-${data['scent'] ?? product.scent}-${data['size']}-${data['borrowBottle']}',
      product: product,
      scent: data['scent'] as String? ?? product.scent,
      size: data['size'] as String? ?? '500 mL',
      unitPrice: (data['unitPrice'] as num? ?? 0).toDouble(),
      borrowBottle: data['borrowBottle'] as bool? ?? false,
      quantity: data['quantity'] as int? ?? 1,
    );
  }
}
