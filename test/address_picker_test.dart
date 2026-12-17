import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:refillronda_application/widgets/address_form.dart';

void main() {
  testWidgets('Offline province, city and barangay selections cascade', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(320, 568));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.runAsync(() async {
      await rootBundle.loadStructuredData<Map<String, dynamic>>(
        'assets/ph_locations.json',
        (s) async => jsonDecode(s) as Map<String, dynamic>,
      );
    });
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: AddressForm(values: {}, legacy: false)),
      ),
    );
    await tester.pumpAndSettle();
    Future<void> choose(String label, String name) async {
      final arrow = find.byTooltip('Select $label');
      await tester.ensureVisible(arrow);
      await tester.pumpAndSettle();
      await tester.tap(arrow);
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField).last, name);
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(ListTile, name));
      await tester.pumpAndSettle();
      expect(find.text(name), findsOneWidget);
    }

    await choose('province / metro manila', 'Davao del Sur');
    await choose('city or municipality', 'Davao City');
    await choose('barangay', 'Matina Crossing');
    await tester.enterText(find.byKey(const ValueKey('zip')), '8000');
    await choose('province / metro manila', 'Cebu');
    for (final old in ['Matina Crossing', 'Davao City', '8000']) {
      expect(find.text(old), findsNothing);
    }
  });
}
