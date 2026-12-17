import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:refillronda_application/core/app_colors.dart';
import 'package:refillronda_application/core/ronda_theme.dart';
import 'package:refillronda_application/models/refill_order.dart';
import 'package:refillronda_application/widgets/admin_order_status.dart';

void main() {
  Future<void> open(
    WidgetTester tester,
    String method,
    Future<void> Function(String, String?) save,
  ) async {
    final order = RefillOrder.fromMap('ORD-0001', {
      'fulfillmentMethod': method,
    });
    await tester.pumpWidget(
      MaterialApp(
        theme: rondaTheme(),
        home: Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () => showAdminOrderStatus(context, order, save),
              child: const Text('Update status'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Update status'));
    await tester.pumpAndSettle();
  }

  testWidgets('Pickup confirms the order and status only after saving', (
    tester,
  ) async {
    final saved = Completer<void>();
    String? submitted;
    await open(tester, 'Pickup', (value, reason) {
      expect(reason, isNull);
      submitted = value;
      return saved.future;
    });
    expect(find.text('Out for delivery'), findsNothing);
    expect(find.text('Delivered'), findsNothing);
    expect(find.text('Picked up'), findsOneWidget);
    await tester.tap(find.text('Ready for pickup'));
    await tester.pumpAndSettle();
    expect(submitted, 'Ready for pickup');
    expect(find.byType(SnackBar), findsNothing);
    saved.complete();
    await tester.pumpAndSettle();
    expect(
      find.text('Order #ORD-0001 updated to Ready for pickup.'),
      findsOneWidget,
    );
    expect(
      tester.widget<SnackBar>(find.byType(SnackBar)).backgroundColor,
      rrDeepGreen,
    );
  });

  testWidgets('Delivery excludes pickup and reports a failed update', (
    tester,
  ) async {
    await open(tester, 'Delivery', (_, _) async => throw StateError('failed'));
    expect(find.text('Ready for pickup'), findsNothing);
    expect(find.text('Picked up'), findsNothing);
    expect(find.text('Delivered'), findsOneWidget);
    await tester.tap(find.text('Out for delivery'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Could not update order'), findsOneWidget);
    expect(find.textContaining('updated to'), findsNothing);
  });

  testWidgets('Keeping the same status does not save or notify', (
    tester,
  ) async {
    var saves = 0;
    await open(tester, 'Store pickup', (_, _) async {
      saves++;
    });
    await tester.tap(find.text('Placed'));
    await tester.pumpAndSettle();
    expect(saves, 0);
    expect(find.byType(SnackBar), findsNothing);
  });

  for (final choice in ['Item out of stock', 'Other reason']) {
    testWidgets('Admin must confirm a cancellation with $choice', (
      tester,
    ) async {
      final changes = <(String, String?)>[];
      await open(tester, 'Pickup', (value, reason) async {
        changes.add((value, reason));
      });
      await tester.tap(find.text('Cancelled'));
      await tester.pumpAndSettle();
      expect(changes, isEmpty);
      expect(find.text('Cancel order ORD-0001?'), findsOneWidget);
      OutlinedButton confirm() => tester.widget<OutlinedButton>(
        find.widgetWithText(OutlinedButton, 'Confirm cancellation'),
      );
      expect(confirm().onPressed, isNull);
      await tester.tap(find.byType(DropdownButton<String>));
      await tester.pumpAndSettle();
      expect(find.text('Outside delivery area'), findsNothing);
      await tester.tap(find.text(choice).last);
      await tester.pumpAndSettle();
      if (choice == 'Other reason') {
        await tester.enterText(find.byType(TextField), '   ');
        await tester.pumpAndSettle();
        expect(confirm().onPressed, isNull);
        await tester.enterText(find.byType(TextField), '  Stock damaged  ');
        await tester.pumpAndSettle();
      }
      expect(changes, isEmpty);
      await tester.tap(find.text('Confirm cancellation'));
      await tester.pumpAndSettle();
      expect(changes.single, (
        'Cancelled',
        choice == 'Other reason' ? 'Stock damaged' : choice,
      ));
    });
  }

  testWidgets('Keep order dismisses the admin cancellation without a write', (
    tester,
  ) async {
    await open(tester, 'Delivery', (_, _) async => fail('unexpected write'));
    await tester.tap(find.text('Cancelled'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Keep order'));
    await tester.pumpAndSettle();
    expect(find.byType(SnackBar), findsNothing);
    expect(find.byType(AlertDialog), findsNothing);
  });

  test('Completed sales include collections and deliveries', () {
    expect(RefillOrder.isCompleted('Picked up'), isTrue);
    expect(RefillOrder.isCompleted('Delivered'), isTrue);
    expect(RefillOrder.isCompleted('Ready for pickup'), isFalse);
  });
}
