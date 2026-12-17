import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:refillronda_application/core/ronda_theme.dart';
import 'package:refillronda_application/models/cart_line.dart';
import 'package:refillronda_application/models/product.dart';
import 'package:refillronda_application/models/customer_profile.dart';
import 'package:refillronda_application/models/refill_order.dart';
import 'package:refillronda_application/screens/cart_screen.dart';
import 'package:refillronda_application/screens/checkout_screen.dart';
import 'package:refillronda_application/screens/order_confirmation_screen.dart';
import 'package:refillronda_application/screens/orders_screen.dart';
import 'package:refillronda_application/screens/product_sheet.dart';

import 'package:refillronda_application/widgets/order_cancellation.dart';
import 'package:refillronda_application/widgets/delivery_address_editor.dart';

void main() {
  final product = expandProductVarieties(products).first;
  final line = CartLine(
    key: 'dish-lemon',
    product: product,
    scent: product.scent,
    size: '1 L',
    unitPrice: 80,
    borrowBottle: true,
    quantity: 2,
  );
  final order = RefillOrder(
    id: 'RR-EXAMPLE',
    lines: [line],
    subtotal: 160,
    deposit: 100,
    deliveryFee: 49,
    method: 'Delivery',
    schedule: 'Saturday · 10:00 AM – 12:00 PM',
    address: '123 Example Street',
    payment: 'GCash',
    status: 'Out for delivery',
  );

  Future<void> start(WidgetTester tester, Widget home) async {
    await tester.binding.setSurfaceSize(const Size(320, 568));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(MaterialApp(theme: rondaTheme(), home: home));
    await tester.pumpAndSettle();
  }

  Future<void> reach(WidgetTester tester, String label) async {
    await tester.scrollUntilVisible(
      find.text(label),
      120,
      scrollable: find
          .byWidgetPredicate(
            (w) => w is Scrollable && w.axisDirection == AxisDirection.down,
          )
          .first,
    );
    await tester.pumpAndSettle();
  }

  testWidgets('product options and add animation preserve the chosen refill', (
    tester,
  ) async {
    (String, double, bool, int)? selection;
    await start(
      tester,
      Scaffold(
        body: Builder(
          builder: (context) => TextButton(
            onPressed: () => showModalBottomSheet<void>(
              context: context,
              isScrollControlled: true,
              backgroundColor: Colors.transparent,
              builder: (_) => ProductSheet(
                product: product,
                onAdd: (_, size, price, borrow, qty) =>
                    selection = (size, price, borrow, qty),
              ),
            ),
            child: const Text('Open'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();
    await reach(tester, '1 L');
    await tester.tap(find.text('1 L'));
    await tester.pumpAndSettle();
    await reach(tester, 'Borrow a bottle');
    await tester.tap(find.text('Borrow a bottle'));
    await tester.pumpAndSettle();
    await reach(tester, 'Quantity');
    await tester.tap(find.byTooltip('Increase quantity'));
    await tester.pumpAndSettle();
    await tester.tap(find.textContaining('Add to bag'));
    await tester.pump(const Duration(milliseconds: 240));
    expect(selection, ('1 L', product.prices[1], true, 2));
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpAndSettle();
    expect(find.byType(ProductSheet), findsNothing);
  });

  testWidgets('review allows edits before a single confirmed submission', (
    tester,
  ) async {
    var submissions = 0;
    final checkout = CheckoutScreen(
      lines: [line],
      subtotal: 160,
      deposit: 100,
      onPlaceOrder: (_, _, preference) async {
        expect(preference, isNull);
        submissions++;
      },
    );
    await start(
      tester,
      Scaffold(
        body: Builder(
          builder: (context) => TextButton(
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute<void>(builder: (_) => checkout),
            ),
            child: const Text('Open checkout'),
          ),
        ),
      ),
    );
    Future<void> tap(String text) async {
      await tester.tap(find.textContaining(text));
      await tester.pumpAndSettle();
    }

    await tap('Open checkout');
    await tap('Place order');
    await tap('Back to checkout');
    await tap('Place order');
    await tap('Edit bag');
    expect(find.text('Open checkout'), findsOneWidget);
    expect(submissions, 0);
    await tap('Open checkout');
    await tap('Place order');
    await tester.tap(find.text('Confirm order'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));
    expect(submissions, 1);
    expect(find.text('Submitting your order…'), findsOneWidget);
  });
  testWidgets('bag quantity buttons send opposite changes', (tester) async {
    final updates = <int>[];
    await start(
      tester,
      CartScreen(
        lines: [line],
        subtotal: 160,
        deposit: 100,
        onQuantity: (_, delta) => updates.add(delta),
        onCheckout: () {},
        onBrowse: () {},
      ),
    );
    await tester.tap(find.byIcon(Icons.remove));
    await tester.tap(find.byIcon(Icons.add));
    expect(updates, [-1, 1]);
    await reach(tester, 'Estimated total');
    expect(find.text('₱260.00'), findsOneWidget);
  });

  testWidgets(
    'delivery, GCash proof and checkout review fit a compact screen',
    (tester) async {
      var placed = false;
      await start(
        tester,
        CheckoutScreen(
          lines: [line],
          subtotal: 160,
          deposit: 100,
          rewardPoints: 120,
          profile: CustomerProfile(name: 'Sam', address: order.address),
          onPlaceOrder: (_, _, _) async {
            placed = true;
          },
        ),
      );
      await tester.tap(find.text('Delivery'));
      await tester.pumpAndSettle();
      await reach(tester, 'GCash');
      await tester.tap(find.text('GCash'));
      await tester.pumpAndSettle();
      await reach(tester, 'Upload image');
      await tester.tap(find.textContaining('Place order'));
      await tester.pumpAndSettle();
      expect(placed, isFalse);
      expect(find.textContaining('Upload a GCash screenshot'), findsOneWidget);
      await reach(tester, 'Order total');
      expect(find.text('₱309.00'), findsOneWidget);
    },
  );

  for (final primary in [true, false]) {
    testWidgets('Delivery saves address with primary set to $primary', (
      tester,
    ) async {
      await tester.binding.setSurfaceSize(const Size(420, 1400));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      AddressPreference? saved;
      String? destination;
      await tester.pumpWidget(
        MaterialApp(
          theme: rondaTheme(),
          home: CheckoutScreen(
            lines: [line],
            subtotal: 160,
            deposit: 100,
            profile: const CustomerProfile(
              name: 'Sam',
              address: 'Old street',
              isPrimaryAddress: false,
            ),
            onPlaceOrder: (order, _, preference) async {
              destination = order.address;
              saved = preference;
            },
          ),
        ),
      );
      Future<void> tap(String label) async {
        final target = find.textContaining(label).first;
        await tester.ensureVisible(target);
        await tester.pumpAndSettle();
        await tester.tap(target);
        await tester.pumpAndSettle();
      }

      await tap('Delivery');
      expect(find.text('Old street'), findsNothing);
      await tap('Use saved address');
      expect(
        tester
            .widget<CheckboxListTile>(find.byType(CheckboxListTile).first)
            .value,
        false,
      );
      tester
          .widget<DeliveryAddressEditor>(find.byType(DeliveryAddressEditor))
          .onChanged('New street, 8000', {
            'street': 'New street',
            'zip': '8000',
          });
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<CheckboxListTile>(find.byType(CheckboxListTile).first)
            .value,
        true,
      );
      if (!primary) await tap('Set as primary address');
      await tap('Place order');
      expect(saved, isNull);
      await tester.tap(find.text('Confirm order'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 350));
      expect(destination, 'New street, 8000');
      expect(saved?.details['zip'], '8000');
      expect(saved?.primary, primary);
    });
  }

  testWidgets('only delivered orders offer Reorder', (tester) async {
    for (final status in [
      'Placed',
      'Confirmed',
      'Preparing',
      'Ready for pickup',
      'Picked up',
      'Completed',
      'Cancelled',
      'Delivered',
    ]) {
      final candidate = RefillOrder.fromMap('sample', {
        ...order.toMap(),
        'status': status,
      });
      RefillOrder? selected;
      await start(
        tester,
        OrdersScreen(
          orders: [candidate],
          onReorder: (value) => selected = value,
        ),
      );
      final button = find.text('Reorder');
      if (status == 'Delivered') {
        await tester.ensureVisible(button);
        await tester.pumpAndSettle();
        await tester.tap(button);
        expect(selected, same(candidate));
      } else {
        expect(button, findsNothing, reason: status);
      }
    }
  });
  testWidgets('order filters and details preserve the selected order', (
    tester,
  ) async {
    var reorders = 0;
    await start(
      tester,
      OrdersScreen(orders: [order], onReorder: (_) => reorders++),
    );
    await tester.ensureVisible(find.text('History'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('History'));
    await tester.pumpAndSettle();
    expect(find.text('No past orders'), findsOneWidget);
    await tester.ensureVisible(find.text('In progress'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('In progress'));
    await tester.pumpAndSettle();
    expect(find.text('Reorder'), findsNothing);
    expect(reorders, 0);
    await tester.ensureVisible(find.text(order.id));
    await tester.pumpAndSettle();
    await tester.tap(find.text(order.id));
    await tester.pumpAndSettle();
    expect(find.text('Order details'), findsOneWidget);
    expect(find.text(order.address), findsOneWidget);
    await reach(tester, 'Order total');
    expect(find.text('₱309.00'), findsOneWidget);
  });

  testWidgets(
    'custom cancellation reason is required and keeping order dismisses review',
    (tester) async {
      final placed = RefillOrder.fromMap('example', {
        'status': 'Placed',
        'paymentMethod': 'GCash',
      });
      await start(
        tester,
        Scaffold(
          body: OrderCancellation(order: placed, admin: false, data: const {}),
        ),
      );
      await tester.tap(find.text('Cancel order'));
      await tester.pumpAndSettle();
      OutlinedButton confirm() => tester.widget<OutlinedButton>(
        find.widgetWithText(OutlinedButton, 'Confirm cancellation'),
      );
      expect(confirm().onPressed, isNull);
      await tester.tap(find.byType(DropdownButton<String>));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Other reason').last);
      await tester.pumpAndSettle();
      expect(confirm().onPressed, isNull);
      await tester.enterText(find.byType(TextField), 'Wrong bottle size');
      expect(await tester.pumpAndSettle(), greaterThan(0));
      expect(confirm().onPressed, isNotNull);
      await tester.tap(find.text('Keep order'));
      await tester.pumpAndSettle();
      expect(find.text('Cancel order'), findsOneWidget);
    },
  );

  testWidgets('confirmation leads to the receipt', (tester) async {
    var openedBottles = false;
    await start(
      tester,
      OrderConfirmationScreen(
        order: order,
        onViewBottles: () => openedBottles = true,
      ),
    );
    await reach(tester, 'View borrowed bottles');
    await tester.tap(find.text('View borrowed bottles'));
    expect(openedBottles, isTrue);
    await reach(tester, 'View order details');
    await tester.tap(find.text('View order details'));
    await tester.pumpAndSettle();
    expect(find.text('Order details'), findsOneWidget);
  });
}
