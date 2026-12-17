import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:refillronda_application/core/ronda_theme.dart';
import 'package:refillronda_application/models/customer_profile.dart';
import 'package:refillronda_application/models/refill_plan.dart';
import 'package:refillronda_application/screens/profile_editor_screen.dart';
import 'package:refillronda_application/screens/checkout_screen.dart';

void main() {
  test('Monthly estimates include fees and eligible delivery savings', () {
    expect(RefillPlan.regular.estimate(2000, 2), 2297);
    expect(RefillPlan.family.estimate(2000, 2), 2299);
    expect(RefillPlan.named(null), isNull);
  });

  test('Only primary addresses are prefilled and old checkout defaults are ignored', () {
    final p = CustomerProfile.fromMap({
      'rewardPoints': 123,
      'address': '123 Main Street',
      'preferDelivery': true,
      'preferGCash': true,
    }, fallbackName: 'Sam');
    expect(p.name, 'Sam');
    expect(p.checkoutAddress, '123 Main Street');
    expect(p.toMap().containsKey('preferDelivery'), false);
    expect(p.toMap().containsKey('preferGCash'), false);
    expect(
      CustomerProfile.fromMap({...p.toMap(), 'isPrimaryAddress': false})
          .checkoutAddress,
      '',
    );
    expect(
      const CustomerProfile(
        name: 'Sam',
        address: '  ',
      ).toMap()['isPrimaryAddress'],
      false,
    );
    expect(p.toMap().containsKey('rewardPoints'), false);
    expect(CustomerProfile.normalizePhone('+63 917 123 4567'), '+639171234567');
    expect(CustomerProfile.normalizePhone('09ABC123456789'), isNull);
  });

  testWidgets(
    'Edit profile validates and preserves changes after a failed save',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(320, 568));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      CustomerProfile? saved;
      var attempts = 0;
      await tester.pumpWidget(
        MaterialApp(
          theme: rondaTheme(),
          home: Builder(
            builder: (context) => Scaffold(
              body: TextButton(
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => ProfileEditorScreen(
                      initial: const CustomerProfile(
                        name: 'Sam',
                        address: 'Old address',
                        isPrimaryAddress: false,
                      ),
                      email: 'sam@example.com',
                      onSave: (profile) async {
                        if (++attempts == 1) throw Exception();
                        saved = CustomerProfile.fromMap(profile.toMap());
                      },
                    ),
                  ),
                ),
                child: const Text('Edit'),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Edit'));
      await tester.pumpAndSettle();
      final fields = find.byType(TextFormField);
      await tester.enterText(fields.at(0), 'Sam Rivera');
      await tester.enterText(fields.at(1), 'Sammy');
      await tester.enterText(fields.at(2), '123');
      await tester.tap(find.text('Save changes'));
      await tester.pumpAndSettle();
      expect(attempts, 0);
      await tester.enterText(fields.at(2), '0917 123 4567');
      expect(find.text('Checkout defaults'), findsNothing);
      expect(find.text('Old address'), findsOneWidget);
      await tester.ensureVisible(find.text('Old address'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Old address'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byKey(const ValueKey('zip')), '80000');
      await tester.tap(find.text('Use address'));
      await tester.pumpAndSettle();
      expect(find.text('Enter a valid 4-digit ZIP code.'), findsOneWidget);
      expect(find.text('Enter a place name.'), findsNWidgets(2));
      expect(find.text('Old address'), findsWidgets);
      for (final entry in {
        'street': '123 Main Street',
        'province': 'Davao del Sur',
        'city': 'Davao City',
        'barangay': 'Matina',
        'zip': '8000',
        'landmark': 'Park',
      }.entries) {
        await tester.enterText(find.byKey(ValueKey(entry.key)), entry.value);
      }
      await tester.tap(find.text('Use address'));
      await tester.pumpAndSettle();
      final primary = find.text('Set as primary address');
      await tester.ensureVisible(primary);
      await tester.pumpAndSettle();
      await tester.tap(primary);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Save changes'));
      await tester.pumpAndSettle();
      expect(find.textContaining('Could not save'), findsOneWidget);
      await tester.tap(find.text('Save changes'));
      await tester.pumpAndSettle();
      expect(saved!.name, 'Sam Rivera');
      expect(saved!.preferredName, 'Sammy');
      expect(saved!.phone, '+639171234567');
      expect(saved!.addressDetails['zip'], '8000');
      expect(
        saved!.checkoutAddress,
        '123 Main Street, Matina, Davao City, Davao del Sur, 8000, Landmark: Park',
      );
      expect(find.text('Edit'), findsOneWidget);
    },
  );

  testWidgets(
    'Checkout starts with pickup and cash and shows the address on delivery',
    (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: rondaTheme(),
          home: CheckoutScreen(
            lines: const [],
            subtotal: 500,
            deposit: 0,
            profile: const CustomerProfile(
              name: 'Sam',
              address: '123 Main Street',
            ),
            subscription: 'Ronda Family',
            onPlaceOrder: (_, _, _) async {},
          ),
        ),
      );
      expect(find.text('Delivery address'), findsNothing);
      expect(find.text('GCash payment screenshot *'), findsNothing);
      await tester.tap(find.text('Delivery').first);
      await tester.pumpAndSettle();
      expect(find.text('123 Main Street'), findsOneWidget);
      await tester.scrollUntilVisible(
        find.text('GCash'),
        150,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('GCash'));
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.text('GCash payment screenshot *'),
        150,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('GCash payment screenshot *'), findsOneWidget);
      await tester.scrollUntilVisible(
        find.text('Store pickup'),
        -150,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Store pickup'));
      await tester.pumpAndSettle();
      expect(find.text('Delivery address'), findsNothing);
      await tester.scrollUntilVisible(
        find.text('Cash on pickup'),
        150,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Cash on pickup'));
      await tester.pumpAndSettle();
      expect(find.text('GCash payment screenshot *'), findsNothing);
      await tester.scrollUntilVisible(
        find.text('Ronda Family discount'),
        150,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('-₱50.00'), findsOneWidget);
    },
  );
}
