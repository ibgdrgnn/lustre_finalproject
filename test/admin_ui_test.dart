import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:refillronda_application/core/app_colors.dart';
import 'package:refillronda_application/core/ronda_theme.dart';
import 'package:refillronda_application/screens/admin_dashboard_screen.dart';
import 'package:refillronda_application/screens/admin_modules_screen.dart';
import 'package:refillronda_application/services/admin_repository.dart';
import 'package:refillronda_application/widgets/admin_ui.dart';

typedef _Doc = QueryDocumentSnapshot<Map<String, dynamic>>;

class _FixtureRepository extends Fake implements AdminRepository {
  @override
  Stream<DocumentSnapshot<Map<String, dynamic>>> watchShop() =>
      Stream.value(_ShopSnapshot(logoUrl));
  String? logoUrl;

  @override
  Stream<List<_Doc>> watchOrders() => Stream.value([]);
  @override
  Stream<List<_Doc>> watchProducts() => Stream.value([]);
  @override
  Stream<List<_Doc>> watchContainers() => Stream.value([]);
  @override
  Stream<List<_Doc>> watchCustomers() => Stream.value([]);
}

class _ShopSnapshot extends Fake
    implements DocumentSnapshot<Map<String, dynamic>> {
  _ShopSnapshot(this.url);
  final String? url;
  @override
  Map<String, dynamic> data() => {'logoUrl': url};
}

class _LiveRepository extends _FixtureRepository {
  final orders = StreamController<List<_Doc>>.broadcast();
  @override
  Stream<List<_Doc>> watchOrders() => orders.stream;
}

class _FixtureSnapshot extends Fake implements _Doc {
  _FixtureSnapshot(this.id, this.fields);
  _FixtureSnapshot.order(String status)
    : this('test-order', {'status': status});
  @override
  final String id;
  final Map<String, dynamic> fields;
  @override
  Map<String, dynamic> data() => fields;
}

class _OrderRef extends Fake
    implements DocumentReference<Map<String, dynamic>> {}

class _Delivery extends _FixtureSnapshot {
  _Delivery(String status) : super.order(status);
  @override
  String get id => 'delivery12345';
  @override
  final reference = _OrderRef();
  @override
  Map<String, dynamic> data() => {
    ...super.data(),
    'fulfillmentMethod': 'Delivery',
  };
}

class _CustomerRepository extends _FixtureRepository {
  _CustomerRepository(this.active);
  final bool active;
  final writes = <(String, Map<String, dynamic>)>[];

  @override
  Stream<List<_Doc>> watchCustomers() => Stream.value([
    _FixtureSnapshot('customer-1', {
      'displayName': 'Mia Santos',
      'email': 'mia@example.com',
      'isActive': active,
    }),
  ]);

  @override
  Future<void> updateCustomer(String id, Map<String, dynamic> data) async {
    writes.add((id, data));
  }
}

void main() {
  for (final active in [true, false]) {
    final action = active ? 'Disable account' : 'Enable account';
    testWidgets('$action requires explicit confirmation', (tester) async {
      final repo = _CustomerRepository(active);
      await tester.pumpWidget(
        MaterialApp(
          theme: rondaTheme(),
          home: Scaffold(
            body: AdminModuleScreen(
              section: 5,
              repository: repo,
              onNavigate: (_) {},
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Mia Santos'));
      await tester.pumpAndSettle();
      final toggle = find.byType(Switch);
      await tester.ensureVisible(toggle);
      await tester.pumpAndSettle();
      for (final choice in ['Cancel', 'Back', action]) {
        expect(tester.widget<Switch>(toggle).value, active);
        await tester.tap(toggle);
        await tester.pumpAndSettle();
        expect(find.text('$action?'), findsOneWidget);
        expect(
          find.descendant(
            of: find.byType(AlertDialog),
            matching: find.text('mia@example.com'),
          ),
          findsOneWidget,
        );
        expect(repo.writes, isEmpty);
        if (choice == 'Back') {
          await tester.binding.handlePopRoute();
        } else {
          await tester.tap(find.text(choice));
        }
        await tester.pumpAndSettle();
        expect(find.byType(AlertDialog), findsNothing);
        if (choice != action) expect(repo.writes, isEmpty);
      }
      expect(repo.writes.single.$1, 'customer-1');
      expect(repo.writes.single.$2, {'isActive': !active});
    });
  }

  testWidgets('shop settings offers add or change photo based on saved logo', (
    tester,
  ) async {
    for (final url in [null, 'https://example.org/shop.jpg']) {
      final repo = _FixtureRepository()..logoUrl = url;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: AdminModuleScreen(
              key: UniqueKey(),
              section: 4,
              repository: repo,
              onNavigate: (_) {},
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(
        find.text(url == null ? 'Add photo' : 'Change photo'),
        findsOneWidget,
      );
    }
  });
  testWidgets(
    'delivery filters match truck and badge colors and exclude pickups',
    (tester) async {
      final repo = _LiveRepository();
      addTearDown(repo.orders.close);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: AdminModuleScreen(
              repository: repo,
              section: 6,
              onNavigate: (_) {},
            ),
          ),
        ),
      );
      repo.orders.add([
        _FixtureSnapshot.order('Placed'),
        _Delivery('Placed'),
        _Delivery('Confirmed'),
        _Delivery('Delivered'),
        _Delivery('Cancelled'),
      ]);
      await tester.pumpAndSettle();
      expect(find.text('All  4'), findsOneWidget);
      for (final (label, status, tone) in [
        ('Pending', 'Placed', AlertTone.warning),
        ('In progress', 'Confirmed', AlertTone.info),
        ('Completed', 'Delivered', AlertTone.success),
        ('Cancelled', 'Cancelled', AlertTone.danger),
      ]) {
        final filter = find.text('$label  1');
        await tester.ensureVisible(filter);
        await tester.tap(filter);
        await tester.pumpAndSettle();
        expect(
          tester.widget<Icon>(find.byIcon(Icons.local_shipping_outlined)).color,
          tone.ink,
        );
        expect(tester.widget<Text>(find.text(status)).style?.color, tone.ink);
        expect(
          tester
              .widget<ChoiceChip>(
                find.byWidgetPredicate((w) => w is ChoiceChip && w.selected),
              )
              .selectedColor,
          tone.ink,
        );
      }
    },
  );
  testWidgets('bell and open notification sheet follow order changes', (
    tester,
  ) async {
    final repo = _LiveRepository();
    addTearDown(repo.orders.close);
    await tester.pumpWidget(
      MaterialApp(home: AdminDashboardScreen(repository: repo)),
    );
    await tester.pump();
    await tester.tap(find.text('More'));
    await tester.pumpAndSettle();
    repo.orders.add([_FixtureSnapshot.order('Placed')]);
    await tester.pumpAndSettle();
    final bell = find.byTooltip('Notifications');
    expect(find.descendant(of: bell, matching: find.text('1')), findsOneWidget);
    await tester.tap(bell);
    await tester.pumpAndSettle();
    final row = find.widgetWithText(ListTile, 'Open orders');
    expect(find.descendant(of: row, matching: find.text('1')), findsOneWidget);
    expect(find.textContaining('New ·'), findsOneWidget);
    await tester.tap(find.text('Mark all as read'));
    await tester.pumpAndSettle();
    expect(find.textContaining('New ·'), findsNothing);
    expect(find.descendant(of: bell, matching: find.text('1')), findsNothing);
    expect(find.descendant(of: row, matching: find.text('1')), findsOneWidget);
    repo.orders.add([_FixtureSnapshot.order('Confirmed')]);
    await tester.pumpAndSettle();
    expect(find.descendant(of: bell, matching: find.text('1')), findsOneWidget);
    expect(find.textContaining('· Confirmed'), findsOneWidget);
    repo.orders.add([_FixtureSnapshot.order('Delivered')]);
    await tester.pumpAndSettle();
    expect(find.descendant(of: row, matching: find.text('0')), findsOneWidget);
  });

  test('stock alerts support current and legacy product records', () {
    expect(needsRestock({'stockLabel': 'Low stock'}), isTrue);
    expect(needsRestock({'stock': 'Out of stock'}), isTrue);
    expect(
      needsRestock({'stockLabel': 'Available today', 'stock': 'Low stock'}),
      isFalse,
    );
    expect(
      needsRestock({'stockLabel': 'Low stock', 'isActive': false}),
      isFalse,
    );
  });

  testWidgets('shop overview and tools fit a narrow phone without Firebase', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(320, 568));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final repo = _FixtureRepository();
    int? destination;
    Future<void> open(int section) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: rondaTheme(),
          home: Scaffold(
            body: AdminModuleScreen(
              key: ValueKey(section),
              repository: repo,
              section: section,
              onNavigate: (value) => destination = value,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull, reason: 'Module $section');
    }

    await open(0);
    expect(find.text('Shop overview'), findsOneWidget);
    await tester.tap(find.text('All Time'));
    await tester.pumpAndSettle();
    await tester.tap(
      find.widgetWithText(CheckedPopupMenuItem<String>, 'Today'),
    );
    await tester.pumpAndSettle();
    expect(find.text('Today'), findsOneWidget);
    await tester.tap(find.text('On loan'));
    await tester.pumpAndSettle();
    expect(destination, 7);
    for (final section in [1, 2, 3, 4, 5, 6, 7]) {
      await open(section);
    }
  });

  testWidgets(
    'admin navigation opens stock and return tools on small screens',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(320, 568));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(
        MaterialApp(
          theme: rondaTheme(),
          home: AdminDashboardScreen(repository: _FixtureRepository()),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Products'));
      await tester.pumpAndSettle();
      expect(find.text('Add product'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.tap(find.byTooltip('Notifications'));
      await tester.pumpAndSettle();
      expect(find.text('Return requests'), findsNothing);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      await tester.tap(find.text('More'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Reusable containers'));
      await tester.pumpAndSettle();
      expect(find.text('Scan QR'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('tapping a day displays the matching sales figure', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(320, 568));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      MaterialApp(
        theme: rondaTheme(),
        home: Scaffold(
          body: Padding(
            padding: const EdgeInsets.all(20),
            child: ShopSales(
              sales: 3890,
              paidCount: 12,
              period: 'This Month',
              week: const [200, 435, 0, 16, 222, 150, 310],
              onPeriod: (_) {},
              onReports: () {},
              today: DateTime(2026, 12, 6),
            ),
          ),
        ),
      ),
    );
    expect(find.text('₱1333.00'), findsOneWidget);
    await tester.tap(find.text('Tue'));
    await tester.pumpAndSettle();
    expect(find.text('₱435.00'), findsOneWidget);
    await tester.tap(find.text('Tue'));
    await tester.pumpAndSettle();
    expect(find.text('Last 7 days'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
