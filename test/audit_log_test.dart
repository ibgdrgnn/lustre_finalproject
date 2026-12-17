import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:refillronda_application/core/admin_access.dart';
import 'package:refillronda_application/core/ronda_theme.dart';
import 'package:refillronda_application/models/audit_entry.dart';
import 'package:refillronda_application/screens/admin_modules_screen.dart';
import 'package:refillronda_application/services/admin_repository.dart';

class _AuditRepository extends Fake implements AdminRepository {
  final events = StreamController<List<AuditEntry>>.broadcast();
  final names = StreamController<Map<String, AuditCustomer>>.broadcast();
  @override
  Stream<Map<String, AuditCustomer>> watchCustomerNames() => names.stream;
  int requested = 0;
  @override
  Stream<List<AuditEntry>> watchAuditLog({required int limit}) {
    requested = limit;
    return events.stream;
  }
}

AuditEntry _entry(AuditChange change, String id) => AuditEntry(
  change: change,
  targetId: id,
  actorId: 'admin-1',
  actorEmail: 'shop@example.org',
  createdAt: DateTime(2026, 12, 13, 11, 35),
);

void main() {
  test(
    'a reused customer code never labels earlier events with a new name',
    () {
      final entry = _entry(
        const AuditChange(
          AuditArea.customers,
          'Customer disabled',
          'Customer CUST-0001',
          'Account access disabled',
        ),
        'CUST-0001',
      );
      final names = {
        'CUST-0001': (name: 'New member', createdAt: DateTime(2026, 12, 14)),
      };
      expect(entry.displaySubject(names), 'Previous customer');
      expect(entry.matches('New member', customerNames: names), isFalse);
    },
  );
  test('search audit entries by log number or product number', () {
    final entry = AuditEntry.fromMap({
      'area': 'products',
      'action': 'Product edited',
      'targetId': 'PROD-0039',
      'detail': 'Stock',
      'subject': 'Soap',
      'actorId': adminUid,
      'actorEmail': '',
    }, id: 'LOG-0010');
    expect(entry.actorId, adminUid);
    expect(entry.actor, 'ADMIN-0001');
    expect(entry.matches('admin-0001'), isTrue);
    expect(adminAccountId('another-user'), 'another-user');
    expect(entry.matches('log-0010'), isTrue);
    expect(entry.matches('PROD-0039'), isTrue);
    expect(entry.matches('LOG-0039'), isFalse);
  });

  test('customer audit labels support legacy and blank profile names', () {
    expect(
      auditCustomerName({'displayName': ' Mia Santos ', 'name': 'Old'}),
      'Mia Santos',
    );
    expect(
      auditCustomerName({'displayName': ' ', 'name': 'Noah Reyes'}),
      'Noah Reyes',
    );
    expect(auditCustomerName({'preferredName': 'Jane'}), 'Jane');
    expect(auditCustomerName({'email': 'private@example.org'}), isNull);
  });

  testWidgets(
    'customer audit cards resolve and search names without showing IDs',
    (tester) async {
      final repo = _AuditRepository();
      addTearDown(repo.events.close);
      addTearDown(repo.names.close);
      await tester.pumpWidget(
        MaterialApp(
          theme: rondaTheme(),
          home: Scaffold(
            body: AdminModuleScreen(
              section: 9,
              repository: repo,
              onNavigate: (_) {},
            ),
          ),
        ),
      );
      repo.events.add([
        _entry(
          const AuditChange(
            AuditArea.customers,
            'Customer disabled',
            'Customer uid1',
            'Account access disabled',
          ),
          'uid1',
        ),
        _entry(
          const AuditChange(
            AuditArea.customers,
            'Customer enabled',
            'Customer uid2',
            'Account access enabled',
          ),
          'uid2',
        ),
      ]);
      await tester.pumpAndSettle();
      expect(find.textContaining('uid'), findsNothing);
      repo.names.add({'uid1': (name: 'Mia Santos', createdAt: null)});
      await tester.pumpAndSettle();
      expect(find.text('Mia Santos'), findsOneWidget);
      expect(find.text('Customer name unavailable'), findsOneWidget);
      await tester.tap(find.text('Customer disabled'));
      await tester.pumpAndSettle();
      expect(find.byType(SelectableText), findsNothing);
      repo.names.add({
        'uid1': (name: 'Mia Santos', createdAt: null),
        'uid2': (name: 'Noah Reyes', createdAt: null),
      });
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), 'reyes');
      await tester.pumpAndSettle();
      expect(find.text('Noah Reyes'), findsOneWidget);
      expect(find.text('Mia Santos'), findsNothing);
      expect(find.textContaining('uid'), findsNothing);
    },
  );

  test('admin summaries omit receipt evidence and private customer fields', () {
    final refund = AuditChange.forUpdate(
      AuditArea.refunds,
      'abc123456',
      {'refundStatus': 'Pending review'},
      {'refundStatus': 'Refunded', 'refundNote': 'private reference'},
    )!;
    expect(refund.detail, 'Pending review → Refunded');
    expect(refund.subject, 'RR-ABC1234');
    final settings = AuditChange.forUpdate(
      AuditArea.settings,
      'shop',
      {'hours': '8-5'},
      {'hours': '8-5', 'logoUrl': 'private', 'phone': '12345'},
    )!;
    expect(settings.detail, 'Phone · Shop photo');
    final customer = AuditChange.forUpdate(
      AuditArea.customers,
      'u1',
      {'isActive': true, 'address': 'private', 'customerCode': 'CUST-0001'},
      {'isActive': false},
    )!;
    expect(customer.action, 'Customer disabled');
    expect(customer.subject, 'Customer CUST-0001');
  });

  test('product changes skip identical values and detect archiving', () {
    final before = {
      'name': 'Soap',
      'prices': [10, 20, 30],
      'isActive': true,
    };
    expect(
      AuditChange.forUpdate(AuditArea.products, 'p1', before, {
        'prices': [10.0, 20.0, 30.0],
        'updatedAt': 1,
      }),
      isNull,
    );
    expect(
      AuditChange.forUpdate(AuditArea.products, 'p1', before, {
        'isActive': false,
      })!.action,
      'Product archived',
    );
    expect(
      AuditChange.forUpdate(AuditArea.products, 'p1', null, before)!.action,
      'Product added',
    );
    expect(
      AuditChange.forUpdate(AuditArea.products, 'p1', before, {
        'stockLabel': 'Low stock',
      })!.detail,
      contains('Low stock'),
    );
  });

  test('uses displayed statuses for order changes and return corrections', () {
    final correction = AuditChange.forUpdate(
      AuditArea.bottles,
      'b1',
      {'status': 'Returned'},
      {'status': 'Borrowed'},
    )!;
    expect(correction.detail, 'Returned → On loan');
    final cancel = AuditChange.forUpdate(
      AuditArea.orders,
      'o1',
      {'status': 'Placed'},
      {'status': 'Cancelled', 'refundStatus': 'Pending review'},
    )!;
    expect(cancel.detail, 'Placed → Cancelled · Refund pending review');
  });

  testWidgets('More opens a live, searchable audit log on a narrow phone', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(320, 640));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final repo = _AuditRepository();
    addTearDown(repo.events.close);
    var section = 3;
    await tester.pumpWidget(
      MaterialApp(
        theme: rondaTheme(),
        home: Scaffold(
          body: StatefulBuilder(
            builder: (context, refresh) => AdminModuleScreen(
              repository: repo,
              section: section,
              onNavigate: (n) => refresh(() => section = n),
            ),
          ),
        ),
      ),
    );
    await tester.ensureVisible(find.text('Audit log'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Audit log'));
    await tester.pump();
    expect(repo.requested, 51);
    repo.events.add([]);
    await tester.pumpAndSettle();
    expect(find.text('No changes yet'), findsOneWidget);
    final order = _entry(
      const AuditChange(
        AuditArea.orders,
        'Order status changed',
        'RR-AB12345',
        'Placed → Confirmed',
      ),
      'ab1234567',
    );
    final product = _entry(
      const AuditChange(
        AuditArea.products,
        'Product edited',
        'Refill soap',
        'Description',
      ),
      'soap1',
    );
    repo.events.add([order, product]);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Orders  1'));
    await tester.pumpAndSettle();
    expect(find.text('Product edited'), findsNothing);
    await tester.tap(find.text('Order status changed'));
    await tester.pumpAndSettle();
    expect(find.byType(SelectableText), findsOneWidget);
    await tester.tap(find.text('All  2'));
    await tester.enterText(find.byType(TextField), 'SOAP1');
    await tester.pumpAndSettle();
    expect(find.text('Product edited'), findsOneWidget);
    expect(find.text('Order status changed'), findsNothing);
    await tester.tap(find.byTooltip('Clear search'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Back to more tools'));
    await tester.pumpAndSettle();
    expect(section, 3);
    expect(tester.takeException(), isNull);
  });
}
