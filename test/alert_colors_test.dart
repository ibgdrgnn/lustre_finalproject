import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:refillronda_application/core/app_colors.dart';
import 'package:refillronda_application/widgets/admin_ui.dart';
import 'package:refillronda_application/widgets/common_widgets.dart';

void main() {
  test('alert text contrasts with both pale cards and solid notifications', () {
    for (final tone in AlertTone.values) {
      final dark = tone.ink.computeLuminance() + .05;
      expect(
        (tone.surface.computeLuminance() + .05) / dark,
        greaterThanOrEqualTo(4.5),
      );
      expect(1.05 / dark, greaterThanOrEqualTo(4.5));
    }
  });

  test('orders and bottle returns use consistent alert colors', () {
    expect(AlertTone.forOrder('Out for delivery'), AlertTone.info);
    expect(AlertTone.forOrder('Placed'), AlertTone.warning);
    expect(OrderGroup.forStatus('Confirmed'), OrderGroup.inProgress);
    expect(AlertTone.forOrder('Confirmed'), AlertTone.info);
    expect(AlertTone.forOrder('Preparing'), AlertTone.info);
    expect(AlertTone.forOrder('Delivered'), AlertTone.success);
    expect(AlertTone.forOrder('Ready for pickup'), AlertTone.info);
    expect(AlertTone.forOrder('Cancelled'), AlertTone.danger);
    final now = DateTime(2026, 12, 7, 12);
    expect(
      AlertTone.forBottle('Borrowed', '2026-12-07', now),
      AlertTone.warning,
    );
    expect(
      AlertTone.forBottle('Return requested', '2026-12-14', now),
      AlertTone.warning,
    );
    expect(
      AlertTone.forBottle('Returned', '2026-12-01', now),
      AlertTone.success,
    );
  });

  testWidgets('colored customer and admin alerts keep labels, icons and taps', (
    tester,
  ) async {
    var opened = false;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Column(
            children: [
              ShopAlert(
                'Low stock!',
                Icons.error_rounded,
                () => opened = true,
                tone: AlertTone.danger,
              ),
              const InfoCard(
                icon: Icons.schedule_rounded,
                title: 'Return reminder',
                message: 'Due today',
                tone: AlertTone.warning,
              ),
            ],
          ),
        ),
      ),
    );
    expect(
      tester.widget<Icon>(find.byIcon(Icons.error_rounded)).color,
      rrAlertRed,
    );
    expect(
      tester.widget<Icon>(find.byIcon(Icons.schedule_rounded)).color,
      rrAlertAmber,
    );
    expect(find.text('Due today'), findsOneWidget);
    await tester.tap(find.text('Low stock!'));
    expect(opened, isTrue);
  });
}
