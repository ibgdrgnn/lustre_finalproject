import 'package:flutter/material.dart';

class Product {
  const Product({
    required this.id,
    required this.name,
    required this.category,
    required this.scent,
    this.varieties = const [],
    required this.icon,
    required this.prices,
    required this.description,
    this.stock = 'Available today',
    this.imageUrl,
  });
  final String id;
  final String name;
  final String category;
  final String scent;
  final List<String> varieties;
  final IconData icon;
  final List<double> prices;
  final String description;
  final String stock;
  final String? imageUrl;
  String? get imageAsset {
    if (imageUrl != null && imageUrl!.trim().isNotEmpty) {
      final img = imageUrl!.trim();
      if (img.startsWith('http://') ||
          img.startsWith('https://') ||
          img.startsWith('assets/')) {
        return img;
      }
      return 'https://res.cloudinary.com/chpfnou2/image/upload/$img';
    }
    final lowerId = id.toLowerCase();
    final lowerName = name.toLowerCase();
    final lowerScent = scent.toLowerCase();

    // Dishwashing Liquid
    if (lowerId == 'dish' || lowerName.contains('dishwashing')) {
      if (lowerScent.contains('lemon')) return 'assets/products/dishwashing_lemon.jpg';
      if (lowerScent.contains('apple')) return 'assets/products/dishwashing_green_apple.jpg';
      return 'assets/products/dishwashing_calamansi.jpg';
    }

    // Laundry Detergent
    if (lowerId == 'laundry' || lowerName.contains('laundry')) {
      if (lowerScent.contains('ocean') || lowerScent.contains('breeze')) {
        return 'assets/products/laundry_ocean_breeze.jpg';
      }
      if (lowerScent.contains('baby') || lowerScent.contains('powder')) {
        return 'assets/products/laundry_baby_powder.jpg';
      }
      if (lowerScent.contains('lavender')) {
        return 'assets/products/laundry_lavender.jpg';
      }
      return 'assets/products/laundry_fresh_linen.jpg';
    }

    // Fabric Conditioner
    if (lowerId == 'conditioner' || lowerName.contains('conditioner')) {
      if (lowerScent.contains('cotton')) {
        return 'assets/products/conditioner_fresh_cotton.jpg';
      }
      if (lowerScent.contains('rose')) {
        return 'assets/products/conditioner_rose.jpg';
      }
      if (lowerScent.contains('rain') || lowerScent.contains('spring')) {
        return 'assets/products/conditioner_spring_rain.jpg';
      }
      return 'assets/products/conditioner_morning_blossom.jpg';
    }

    // Hand Soap
    if (lowerId == 'soap' || (lowerName.contains('hand soap') && !lowerName.contains('foam'))) {
      if (lowerScent.contains('aloe')) {
        return 'assets/products/soap_aloe_vera.jpg';
      }
      if (lowerScent.contains('cucumber')) {
        return 'assets/products/soap_cucumber.jpg';
      }
      if (lowerScent.contains('honey') || lowerScent.contains('oat')) {
        return 'assets/products/soap_honey_oat.jpg';
      }
      return 'assets/products/soap_lavender.jpg';
    }

    // Daily Shampoo
    if (lowerId.startsWith('shampoo') || lowerName.contains('shampoo')) {
      if (lowerScent.contains('coconut')) {
        return 'assets/products/shampoo_coconut.jpg';
      }
      if (lowerScent.contains('mint')) {
        return 'assets/products/shampoo_herbal_mint.jpg';
      }
      if (lowerScent.contains('argan')) {
        return 'assets/products/shampoo_argan_oil.jpg';
      }
      return 'assets/products/shampoo_aloe_green_tea.jpg';
    }

    // Body Wash
    if (lowerId.startsWith('body-wash') || lowerName.contains('body wash')) {
      if (lowerScent.contains('cucumber') || lowerScent.contains('mint')) {
        return 'assets/products/body_wash_cucumber_mint.jpg';
      }
      if (lowerScent.contains('cherry') || lowerScent.contains('blossom')) {
        return 'assets/products/body_wash_cherry_blossom.jpg';
      }
      if (lowerScent.contains('shea')) {
        return 'assets/products/body_wash_shea_butter.jpg';
      }
      return 'assets/products/body_wash_coconut_milk.jpg';
    }

    // Fabric Freshener
    if (lowerId.startsWith('fabric-spray') || lowerName.contains('freshener')) {
      if (lowerScent.contains('baby') || lowerScent.contains('powder')) {
        return 'assets/products/fabric_freshener_baby_powder.jpg';
      }
      if (lowerScent.contains('floral')) {
        return 'assets/products/fabric_freshener_floral.jpg';
      }
      if (lowerScent.contains('vanilla')) {
        return 'assets/products/fabric_freshener_vanilla.jpg';
      }
      return 'assets/products/fabric_freshener_cotton_breeze.jpg';
    }

    // Hand Sanitizer
    if (lowerId.startsWith('hand-sanitizer') || lowerName.contains('sanitizer')) {
      if (lowerScent.contains('aloe')) {
        return 'assets/products/sanitizer_aloe.jpg';
      }
      if (lowerScent.contains('citrus')) {
        return 'assets/products/sanitizer_citrus.jpg';
      }
      if (lowerScent.contains('tea tree')) {
        return 'assets/products/sanitizer_tea_tree.jpg';
      }
      return 'assets/products/sanitizer_unscented.jpg';
    }

    // Foaming Hand Wash
    if (lowerId.startsWith('dish-soap') || lowerName.contains('foaming')) {
      if (lowerScent.contains('green tea')) {
        return 'assets/products/foaming_green_tea.jpg';
      }
      if (lowerScent.contains('lavender')) {
        return 'assets/products/foaming_lavender.jpg';
      }
      if (lowerScent.contains('apple')) {
        return 'assets/products/foaming_apple_blossom.jpg';
      }
      return 'assets/products/foaming_cucumber_mint.jpg';
    }

    // Kitchen Degreaser
    if (lowerId.startsWith('degreaser') || lowerName.contains('degreaser')) {
      if (lowerScent.contains('lemon')) {
        return 'assets/products/degreaser_lemon.jpg';
      }
      if (lowerScent.contains('calamansi')) {
        return 'assets/products/degreaser_calamansi.jpg';
      }
      if (lowerScent.contains('grapefruit')) {
        return 'assets/products/degreaser_grapefruit.jpg';
      }
      return 'assets/products/degreaser_orange_peel.jpg';
    }

    return null;
  }

  List<String> get sizes => const ['500 mL', '1 L', '2 L'];

  Map<String, dynamic> toMap() => {
    'name': name,
    'category': category,
    'scent': scent,
    'prices': prices,
    'stockLabel': stock,
    'description': description,
    'imageUrl': imageUrl,
    'varieties': varieties,
    'isActive': true,
  };

  factory Product.fromMap(String id, Map<String, dynamic> data) {
    final category = data['category'] as String? ?? 'Home care';
    final priceValues = (data['prices'] as List<dynamic>?) ?? const [0, 0, 0];
    final imageUrl = data['imageUrl'] as String? ?? data['image'] as String?;
    return Product(
      id: id,
      name: data['name'] as String? ?? 'Refill product',
      category: category,
      scent: data['scent'] as String? ?? 'Everyday',
      imageUrl: imageUrl,
      varieties:
          ((data['varieties'] as List<dynamic>?)?.cast<String>() ??
                  const <String>[])
              .where((value) => value.trim().isNotEmpty)
              .toList()
            ..addAll(
              ((data['varieties'] as List<dynamic>?)?.cast<String>() ??
                          const <String>[])
                      .isEmpty
                  ? products
                        .firstWhere(
                          (p) => p.id == id,
                          orElse: () => Product(
                            id: id,
                            name: 'Refill product',
                            category: category,
                            scent: data['scent'] as String? ?? 'Everyday',
                            icon: Icons.cleaning_services_outlined,
                            prices: const [0, 0, 0],
                            description: '',
                          ),
                        )
                        .varieties
                  : const <String>[],
            ),
      icon: _iconFor(data['catalogKey'] as String? ?? id, category),
      prices: priceValues.map((value) => (value as num).toDouble()).toList(),
      description: data['description'] as String? ?? '',
      stock: data['stockLabel'] as String? ?? 'Available today',
    );
  }

  static IconData _iconFor(String id, String category) {
    if (id.contains('dish')) return Icons.local_drink_outlined;
    if (id.contains('laundry')) return Icons.bubble_chart_outlined;
    if (id.contains('soap')) return Icons.spa_outlined;
    if (id.contains('conditioner')) return Icons.local_laundry_service_outlined;
    if (id.contains('shampoo')) return Icons.water_drop_outlined;
    if (category == 'Kitchen') return Icons.kitchen_outlined;
    if (category == 'Laundry') return Icons.local_laundry_service_outlined;
    return Icons.cleaning_services_outlined;
  }
}

/// Expands each product's available scents into separate catalog listings.
List<Product> expandProductVarieties(Iterable<Product> source) {
  final expanded = <Product>[];
  for (final product in source) {
    final choices = product.varieties.isEmpty
        ? <String>[product.scent]
        : product.varieties;
    for (final variety in choices) {
      final slug = variety.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]+'), '-');
      final name = product.name.toLowerCase().contains(variety.toLowerCase())
          ? product.name
          : '${product.name} - $variety';
      final id = product.id.endsWith('-$slug')
          ? product.id
          : '${product.id}-$slug';
      expanded.add(
        Product(
          id: id,
          name: name,
          category: product.category,
          scent: variety,
          icon: product.icon,
          prices: product.prices,
          description: product.description,
          stock: product.stock,
          imageUrl: product.imageUrl,
        ),
      );
    }
  }
  return expanded;
}

const List<Product> products = [
  Product(
    id: 'dish',
    name: 'Dishwashing Liquid',
    category: 'Kitchen',
    scent: 'Calamansi',
    varieties: ['Calamansi', 'Lemon', 'Green Apple'],
    icon: Icons.local_drink_outlined,
    prices: [45, 82, 155],
    description:
        'A calamansi-scented refill that cuts through grease and rinses clean.',
  ),
  Product(
    id: 'laundry',
    name: 'Laundry Detergent',
    category: 'Laundry',
    scent: 'Fresh Linen',
    varieties: ['Fresh Linen', 'Lavender', 'Baby Powder', 'Ocean Breeze'],
    icon: Icons.bubble_chart_outlined,
    prices: [48, 85, 162],
    description:
        'Everyday detergent for a clean wash with a fresh linen scent.',
  ),
  Product(
    id: 'soap',
    name: 'Hand Soap',
    category: 'Personal care',
    scent: 'Lavender',
    varieties: ['Lavender', 'Aloe Vera', 'Cucumber', 'Honey Oat'],
    icon: Icons.spa_outlined,
    prices: [55, 99, 188],
    description:
        'A gentle lavender hand soap refill for sinks around your home.',
  ),
  Product(
    id: 'conditioner',
    name: 'Fabric Conditioner',
    category: 'Laundry',
    scent: 'Morning Blossom',
    varieties: ['Morning Blossom', 'Fresh Cotton', 'Rose', 'Spring Rain'],
    icon: Icons.local_laundry_service_outlined,
    prices: [42, 75, 144],
    description:
        'Softens fabrics and leaves a light morning blossom fragrance.',
  ),
  Product(
    id: 'shampoo',
    name: 'Daily Shampoo',
    category: 'Personal care',
    scent: 'Aloe & Green Tea',
    varieties: ['Aloe & Green Tea', 'Coconut', 'Herbal Mint', 'Argan Oil'],
    icon: Icons.water_drop_outlined,
    prices: [72, 135, 258],
    description: 'A daily shampoo refill with soothing aloe and green tea.',
  ),
  Product(
    id: 'body-wash',
    name: 'Body Wash',
    category: 'Personal care',
    scent: 'Coconut Milk',
    varieties: [
      'Coconut Milk',
      'Cucumber Mint',
      'Cherry Blossom',
      'Shea Butter',
    ],
    icon: Icons.water_drop_outlined,
    prices: [85, 155, 298],
    description: 'A gentle body wash refill with a soft coconut milk scent.',
  ),
  Product(
    id: 'hand-sanitizer',
    name: 'Hand Sanitizer',
    category: 'Personal care',
    scent: 'Unscented',
    varieties: ['Unscented', 'Aloe', 'Citrus', 'Tea Tree'],
    icon: Icons.sanitizer_outlined,
    prices: [60, 110, 210],
    description: 'An unscented sanitizer refill for home and on the go.',
  ),
  Product(
    id: 'dish-soap',
    name: 'Foaming Hand Wash',
    category: 'Personal care',
    scent: 'Cucumber Mint',
    varieties: ['Cucumber Mint', 'Green Tea', 'Lavender', 'Apple Blossom'],
    icon: Icons.soap_outlined,
    prices: [58, 105, 198],
    description: 'A light cucumber mint foaming hand wash refill.',
  ),
  Product(
    id: 'fabric-spray',
    name: 'Fabric Freshener',
    category: 'Laundry',
    scent: 'Cotton Breeze',
    varieties: ['Cotton Breeze', 'Baby Powder', 'Floral', 'Vanilla'],
    icon: Icons.local_laundry_service_outlined,
    prices: [62, 115, 220],
    description: 'A fabric freshener refill with a clean cotton breeze scent.',
  ),
  Product(
    id: 'degreaser',
    name: 'Kitchen Degreaser',
    category: 'Kitchen',
    scent: 'Orange Peel',
    varieties: ['Orange Peel', 'Lemon', 'Calamansi', 'Grapefruit'],
    icon: Icons.kitchen_outlined,
    prices: [55, 100, 190],
    description:
        'An orange peel kitchen refill that helps lift everyday grease.',
  ),
];
