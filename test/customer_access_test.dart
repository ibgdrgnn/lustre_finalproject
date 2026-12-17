import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:refillronda_application/screens/auth_gate.dart';
import 'package:refillronda_application/services/customer_repository.dart';

void main() {
  test('customer flags support legacy records and reactivation', () {
    expect(customerEnabled({}), isTrue);
    expect(customerEnabled({'accountStatus': 'Disabled'}), isFalse);
    expect(customerEnabled({'isActive': false}), isFalse);
    expect(
      customerEnabled({'isActive': true, 'accountStatus': 'Disabled'}),
      isTrue,
    );
  });

  late StreamController<bool> access;
  late List<String> refusals;
  setUp(() {
    access = StreamController<bool>();
    refusals = [];
  });
  tearDown(() {
    unawaited(access.close());
  });

  Widget app() => MaterialApp(
    home: CustomerAccessGate(
      access: access.stream,
      onAllowed: () {},
      onDenied: (reason) async {
        refusals.add(reason);
      },
      child: const Text('Customer home'),
    ),
  );

  testWidgets('requires approval and revokes an open session', (tester) async {
    await tester.pumpWidget(app());
    expect(find.text('Customer home'), findsNothing);
    access.add(true);
    await tester.pump();
    expect(find.text('Customer home'), findsOneWidget);
    access.add(false);
    await tester.pump();
    expect(find.text('Customer home'), findsNothing);
    expect(refusals.single, contains('disabled'));
  });

  testWidgets('a removed profile needs an explicit new sign-in', (
    tester,
  ) async {
    await tester.pumpWidget(app());
    access.addError(FirebaseAuthException(code: 'profile-unavailable'));
    await tester.pump();
    expect(find.text('Customer home'), findsNothing);
    expect(refusals.single, contains('sign in again'));
  });

  testWidgets('denied profile read never opens customer home', (tester) async {
    await tester.pumpWidget(app());
    access.addError(
      FirebaseException(plugin: 'cloud_firestore', code: 'permission-denied'),
    );
    await tester.pump();
    expect(find.text('Customer home'), findsNothing);
    expect(refusals.single, contains('disabled'));
  });

  testWidgets('offline verification times out without granting access', (
    tester,
  ) async {
    await tester.pumpWidget(app());
    await tester.pump(const Duration(seconds: 16));
    expect(find.text('Customer home'), findsNothing);
    expect(refusals.single, contains('connection'));
  });
}
