import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/product.dart';
import '../models/product_inventory.dart';

class ProductRepository {
  ProductRepository({FirebaseFirestore? firestore})
    : _firestore = firestore ?? FirebaseFirestore.instance;

  final FirebaseFirestore _firestore;

  Stream<List<Product>> watchProducts() =>
      _firestore.collection('products').snapshots().map((snapshot) {
        final inventory = ProductInventory.fromRecords({
          for (final doc in snapshot.docs) doc.id: doc.data(),
        });
        return inventory.active.map((item) => item.product).toList();
      });
}
