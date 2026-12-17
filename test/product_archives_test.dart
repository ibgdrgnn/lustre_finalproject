import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:refillronda_application/core/ronda_theme.dart';
import 'package:refillronda_application/models/audit_entry.dart';
import 'package:refillronda_application/models/product.dart';
import 'package:refillronda_application/models/product_inventory.dart';
import 'package:refillronda_application/screens/admin_modules_screen.dart';
import 'package:refillronda_application/services/admin_repository.dart';

typedef _Document = QueryDocumentSnapshot<Map<String, dynamic>>;

// Stand-in for snapshots delivered by the FlutterFire plugin in widget tests.
// ignore: subtype_of_sealed_class
class _ProductDoc extends Fake implements _Document {
  _ProductDoc(this.id, this.values);
  @override
  final String id;
  final Map<String, dynamic> values;
  @override
  Map<String, dynamic> data() => values;
}

class _Repository extends Fake implements AdminRepository {
  final changes = StreamController<List<_Document>>.broadcast();
  List<_Document> records = [];
  final actions = <bool>[];

  @override
  Stream<List<_Document>> watchProducts() async* {
    yield records;
    yield* changes.stream;
  }

  @override
  Future<void> setProductArchived(
    InventoryItem item, {
    required bool archived,
  }) async {
    actions.add(archived);
    records = [
      _ProductDoc(item.id, {...item.data, 'isActive': archived == false}),
    ];
    changes.add(records);
  }
}

void main() {
  test(
    'numbered variants do not duplicate defaults or expose archived stock',
    () {
      final variants = expandProductVarieties(products);
      final records = {
        for (final (index, product) in variants.indexed)
          'PROD-${(index + 1).toString().padLeft(4, '0')}': {
            ...product.toMap(),
            'isActive': index != 1,
            'catalogKey': product.id,
          },
      };
      final inventory = ProductInventory.fromRecords(records);
      expect(inventory.active, hasLength(38));
      expect(inventory.archived.single.id, 'PROD-0002');
      expect(inventory.active.first.product.id, 'PROD-0001');
      expect(
        inventory.active.first.product.imageAsset,
        variants.first.imageAsset,
      );
      expect(inventory.active.first.product.scent, 'Calamansi');
      expect(
        inventory.active.every((item) => item.id.startsWith('PROD-')),
        isTrue,
      );
    },
  );

  test('an archived scent stays hidden even if the family arrives last', () {
    final variant = {
      'isActive': false,
      'stockLabel': 'Low stock',
      'prices': [20, 30, 40],
      'imageUrl': 'https://example.org/image.png',
    };
    final records = {'dish-lemon': variant, 'dish': products.first.toMap()};
    final inventory = ProductInventory.fromRecords(records);
    expect(inventory.archived.single.product.scent, 'Lemon');
    expect(inventory.active.any((i) => i.id == 'dish-lemon'), isFalse);
    expect(inventory.active.any((i) => i.id == 'dish-calamansi'), isTrue);
    final restored = ProductInventory.fromRecords({
      ...records,
      'dish-lemon': {...variant, 'isActive': true},
    });
    expect(restored.archived, isEmpty);
    final product = restored.active
        .singleWhere((i) => i.id == 'dish-lemon')
        .product;
    expect(product.prices, [20, 30, 40]);
    expect(product.stock, 'Low stock');
    expect(product.imageUrl, 'https://example.org/image.png');
    expect(
      AuditChange.forUpdate(AuditArea.products, 'dish-lemon', variant, {
        'isActive': true,
      })!.action,
      'Product restored',
    );
  });

  test('an archived family hides built-in variants and appears once', () {
    final inventory = ProductInventory.fromRecords({
      'dish': {...products.first.toMap(), 'isActive': false},
    });
    expect(
      inventory.active.where(
        (item) =>
            products.first.varieties.any((scent) => item.product.name == ' - '),
      ),
      isEmpty,
    );
    expect(inventory.archived.single.id, 'dish');
  });

  testWidgets('archive, search, cancel and restore on a narrow phone', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(320, 690));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final repo = _Repository();
    addTearDown(repo.changes.close);
    Future<void> tap(Finder finder) async {
      await tester.ensureVisible(finder);
      await tester.pumpAndSettle();
      await tester.tap(finder);
      await tester.pumpAndSettle();
    }

    await tester.pumpWidget(
      MaterialApp(
        theme: rondaTheme(),
        home: Scaffold(
          body: AdminModuleScreen(
            section: 2,
            repository: repo,
            onNavigate: (_) {},
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Archives (0)'), findsOneWidget);
    await tap(find.byTooltip('Options').first);
    await tap(find.text('Archive variant'));
    await tap(find.text('Archive'));
    expect(repo.actions, [true]);
    await tester.drag(
      find.byType(CustomScrollView).first,
      const Offset(0, 600),
    );
    await tester.pumpAndSettle();
    expect(find.text('Archives (1)'), findsOneWidget);
    await tap(find.text('Archives (1)'));
    expect(find.text('Archived products (1)'), findsOneWidget);
    expect(find.textContaining('Calamansi'), findsWidgets);
    await tester.enterText(find.byType(TextField), 'lavender');
    await tester.pumpAndSettle();
    expect(find.text('No matching products'), findsOneWidget);
    await tap(find.byTooltip('Clear search'));
    await tap(find.text('Restore'));
    await tap(find.text('Cancel'));
    expect(repo.actions, [true]);
    await tap(find.text('Restore'));
    await tap(find.text('Restore product'));
    expect(repo.actions, [true, false]);
    expect(find.text('No archived products'), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.text('Archives (0)'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Shop tools shows existing archived products', (tester) async {
    final repo = _Repository()
      ..records = [
        _ProductDoc('previous', {'name': 'Old soap', 'isActive': false}),
      ];
    addTearDown(repo.changes.close);
    await tester.pumpWidget(
      MaterialApp(
        theme: rondaTheme(),
        home: Scaffold(
          body: AdminModuleScreen(
            section: 3,
            repository: repo,
            onNavigate: (_) {},
          ),
        ),
      ),
    );
    await tester.ensureVisible(find.text('Archives'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Archives'));
    await tester.pumpAndSettle();
    expect(find.text('Old soap'), findsOneWidget);
    expect(find.text('Restore'), findsOneWidget);
  });
}
