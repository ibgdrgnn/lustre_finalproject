import 'package:flutter_test/flutter_test.dart';
import 'package:refillronda_application/services/customer_repository.dart';
import 'package:refillronda_application/core/record_ids.dart';
import 'package:refillronda_application/models/bottle_record.dart';
import 'package:refillronda_application/models/refill_order.dart';

void main() {
  test('registration flag matches the server for an identical login', () {
    expect(
      registrationKey('a'),
      'uca978112ca1bbdcafac231b39a23dc4da786eff8147c4e72b9807785afee48bb',
    );
    expect(registrationKey('a'), isNot(registrationKey('b')));
  });
  const old = 'aBCd1234eFghIj567890';

  test('codes are sequential, padded, and grow beyond four digits', () {
    expect(RecordIds.customer(1), 'CUST-0001');
    expect(RecordIds.newOrder(10), 'ORD-0010');
    expect(RecordIds.newBottle(999), 'BTL-0999');
    expect(RecordIds.newOrder(10000), 'ORD-10000');
    expect(() => RecordIds.newOrder(0), throwsArgumentError);
    expect(RefillOrder.displayId(old), 'RR-ABCD123');
    expect(RefillOrder.fromMap('ORD-0012', {}).id, 'ORD-0012');
  });

  test(
    'migrated bottles retain both generations of QR passes and manual codes',
    () {
      const previous = 'ABCD1234EF-Bottle-RR-ORDER12';
      const id = 'BTL-0001';
      expect(BottleRecord.manualCode(id), id);
      bool matches(String value) => BottleRecord.matchesCode(
        id,
        value,
        legacyId: old,
        previousId: previous,
      );
      for (final key in [old, previous, id]) {
        expect(matches('refillronda:bottle:$key'), isTrue);
        expect(matches(key), isTrue);
      }
      expect(matches('refillronda:bottle:${old.toUpperCase()}'), isFalse);
      expect(matches('refillronda:bottle:ABCD1234EF'), isFalse);
      expect(matches('refillronda:bottle:'), isFalse);
      expect(matches('ABCD1234EF'), isTrue);
      expect(matches('abcd1234'), isTrue);
      expect(matches('BTL-0002'), isFalse);
      expect(BottleRecord.matchesCode('BTL-00010', 'BTL-0001'), isFalse);
    },
  );

  test('product and log codes grow independently and never truncate', () {
    expect(RecordIds.product(1), 'PROD-0001');
    expect(RecordIds.product(40), 'PROD-0040');
    expect(RecordIds.audit(1), 'LOG-0001');
    expect(RecordIds.audit(10000), 'LOG-10000');
    expect(() => RecordIds.audit(0), throwsArgumentError);
  });
}
