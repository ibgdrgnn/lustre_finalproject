import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:refillronda_application/widgets/notification_reads.dart';
import 'package:refillronda_application/widgets/customer_order_update.dart';
import 'package:refillronda_application/models/refill_order.dart';

void main() {
  testWidgets('Shop cancellation is new even after reading a prior update', (
    tester,
  ) async {
    final reads = NotificationReads(null, 'customer');
    addTearDown(reads.dispose);
    const group = NotificationReads.customerOrderReads;
    final order = RefillOrder.fromMap('ORD-0001', {
      'status': 'Cancelled',
      'items': [
        <String, dynamic>{'productName': 'Hand Soap'},
      ],
      'cancelledBy': 'admin',
      'cancellationReason': 'Item out of stock',
    });
    expect(order.hasCustomerUpdate, isTrue);
    expect(order.isActiveUpdate, isFalse);
    reads.update(group, ['ORD-0001/Confirmed']);
    await reads.markAll();
    reads.update(group, [order.updateKey]);
    expect(reads.unread, 1);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ListenableBuilder(
            listenable: reads,
            builder: (_, _) => CustomerOrderUpdateTile(
              order: order,
              unread: reads.isUnread(order.updateKey),
              onTap: () => reads.markRead(group, [order.updateKey]),
            ),
          ),
        ),
      ),
    );
    expect(find.text('New · ORD-0001 · Cancelled by shop'), findsOneWidget);
    expect(find.textContaining('Hand Soap'), findsOneWidget);
    expect(find.textContaining('Reason: Item out of stock'), findsOneWidget);
    await tester.tap(find.byType(ListTile));
    await tester.pumpAndSettle();
    expect(reads.unread, 0);
    expect(find.text('ORD-0001 · Cancelled by shop'), findsOneWidget);
    expect(find.textContaining('Reason: Item out of stock'), findsOneWidget);
  });

  test(
    'Previously cancelled orders are included without inventing a reason',
    () {
      final old = RefillOrder.fromMap('ORD-0001', {'status': 'Cancelled'});
      expect(old.hasCustomerUpdate, isTrue);
      expect(old.cancellationReason, isEmpty);
      expect(old.cancelledByShop, isFalse);
    },
  );

  testWidgets('mark all reads only current customer updates', (tester) async {
    expect(NotificationReads.customerOrderReads, 'readOrderNotifications');
    final reads = NotificationReads(null, 'customer');
    addTearDown(reads.dispose);
    reads.update(NotificationReads.customerOrderReads, [
      'one/Confirmed',
      'two/Preparing',
    ]);
    await tester.pumpWidget(
      MaterialApp(home: Scaffold(body: MarkAllReadButton(reads))),
    );
    expect(reads.unread, 2);
    await tester.tap(find.text('Mark all as read'));
    await tester.pumpAndSettle();
    expect(reads.unread, 0);
    expect(
      tester
          .widget<TextButton>(find.byWidgetPredicate((w) => w is TextButton))
          .onPressed,
      isNull,
    );
    reads.update(NotificationReads.customerOrderReads, [
      'two/Preparing',
      'one/Confirmed',
    ]);
    expect(reads.unread, 0);
    reads.update(NotificationReads.customerOrderReads, [
      'two/Preparing',
      'one/Preparing',
    ]);
    expect(reads.unread, 1);
    expect(reads.isUnread('one/Preparing'), isTrue);
    expect(reads.isUnread('two/Preparing'), isFalse);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Mark all as read'));
    await tester.pumpAndSettle();
    expect(reads.unread, 0);
  });
}
