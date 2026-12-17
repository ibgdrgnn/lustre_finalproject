import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:refillronda_application/models/bottle_record.dart';
import 'package:refillronda_application/screens/ronda_screen.dart';

void main() {
  test(
    'a reused number rejects old QR passes and still allows manual lookup',
    () {
      BottleRecord loan(int seconds) => BottleRecord.fromMap('BTL-0001', {
        'borrowedAt': Timestamp(seconds, 0),
      });
      final current = loan(200);
      bool matches(String input) => BottleRecord.matchesCode(
        current.id,
        input,
        borrowedAt: current.borrowedAt,
      );
      expect(matches('refillronda:bottle:BTL-0001'), isFalse);
      expect(matches(loan(100).qrData), isFalse);
      expect(matches(current.qrData), isTrue);
      expect(matches(current.shortCode), isTrue);
      expect(current.shortCode, 'BTL-0001');
    },
  );

  const bottle = BottleRecord(
    id: 'aBcd1234EF567890ghIJ',
    orderId: 'xyz123456',
    productName: 'Fabric Conditioner - Laundry Blossom',
    size: '500 mL',
    deposit: 50,
    status: 'Borrowed',
    returnDue: '2026-12-21',
  );

  test(
    'QR requires the exact bottle ID and manual entry accepts shown codes',
    () {
      expect(bottle.qrData, 'refillronda:bottle:aBcd1234EF567890ghIJ');
      expect(BottleRecord.matchesCode(bottle.id, bottle.qrData), isTrue);
      expect(BottleRecord.matchesCode(bottle.id, bottle.shortCode), isTrue);
      expect(BottleRecord.matchesCode(bottle.id, bottle.id), isTrue);
      expect(BottleRecord.matchesCode(bottle.id, 'aBcd1234'), isTrue);
      expect(BottleRecord.matchesCode(bottle.id, 'abcd12'), isFalse);
      expect(
        BottleRecord.matchesCode(bottle.id, 'refillronda:bottle:aBcd1234'),
        isFalse,
      );
      expect(
        BottleRecord.matchesCode(bottle.id.toUpperCase(), bottle.qrData),
        isFalse,
      );
      expect(
        BottleRecord.matchesCode('aBcd1234EF567890ghIK', bottle.qrData),
        isFalse,
      );
    },
  );

  testWidgets('a customer can open and close the bottle QR on a small phone', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(320, 568));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: RondaScreen(
            bottles: const [bottle],
            orders: const [],
            rewardPoints: 0,
          ),
        ),
      ),
    );
    final button = find.text('Show return QR');
    await tester.scrollUntilVisible(
      button,
      150,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    expect(find.text('Request return'), findsNothing);
    final action = find.ancestor(
      of: button,
      matching: find.bySubtype<FilledButton>(),
    );
    final card = find.ancestor(of: action, matching: find.byType(Card)).first;
    expect(
      tester.getRect(action).left,
      closeTo(tester.getRect(card).left + 14, 0.5),
    );
    await tester.tap(button);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.text('Bottle return pass'), findsOneWidget);
    final qr = find.byType(QrImageView);
    expect(qr, findsOneWidget);
    final size = tester.getSize(qr);
    expect(size.width, greaterThan(180));
    expect(size.height, size.width);
    expect(find.text(bottle.id), findsOneWidget);
    await tester.ensureVisible(find.text('Done'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Done'));
    await tester.pumpAndSettle();
    expect(qr, findsNothing);
  });
}
