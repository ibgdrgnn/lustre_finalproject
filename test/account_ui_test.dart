import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:refillronda_application/core/ronda_theme.dart';
import 'package:refillronda_application/screens/auth_screen.dart';
import 'package:refillronda_application/screens/subscription_screen.dart';

void main() {
  testWidgets('login and registration remain accessible on a compact screen', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(320, 568));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      MaterialApp(theme: rondaTheme(), home: const AuthScreen()),
    );
    expect(find.text('Welcome back'), findsOneWidget);
    expect(find.text('Continue with Google'), findsOneWidget);
    await tester.tap(find.byTooltip('Show password'));
    await tester.pump();
    expect(find.byTooltip('Hide password'), findsOneWidget);
    final signUp = find.text(
      'New to RefillRonda? Create account',
      findRichText: true,
    );
    await tester.scrollUntilVisible(
      signUp,
      160,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pump();
    await tester.tap(signUp);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text('Full name'), findsOneWidget);
    expect(find.text('Mobile number'), findsOneWidget);
    expect(find.text(' *'), findsNWidgets(5));
    final goBack = find.text(
      'Already have an account? Log in',
      findRichText: true,
    );
    await tester.scrollUntilVisible(
      goBack,
      160,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pump();
    await tester.tap(goBack);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text('Welcome back'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets(
    'customer can switch or cancel a subscription from the plan screen',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(320, 568));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      String? active = 'Ronda Regular';
      await tester.pumpWidget(
        MaterialApp(
          theme: rondaTheme(),
          home: Builder(
            builder: (context) => Scaffold(
              body: TextButton(
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => SubscriptionScreen(
                      activePlan: active,
                      onChoose: (plan) async {
                        active = plan;
                      },
                      onCancel: () async {
                        active = null;
                      },
                    ),
                  ),
                ),
                child: const Text('Open plans'),
              ),
            ),
          ),
        ),
      );
      for (final action in ['Ronda Family', 'Cancel current plan']) {
        await tester.tap(find.text('Open plans'));
        await tester.pumpAndSettle();
        final target = action == 'Ronda Family'
            ? find.widgetWithText(PlanCard, action)
            : find.text(action);
        await tester.scrollUntilVisible(
          target,
          180,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.pumpAndSettle();
        await tester.tap(target);
        await tester.pumpAndSettle();
        final switching = action == 'Ronda Family';
        if (switching) {
          await tester.tap(find.text('Review Ronda Family'));
          await tester.pumpAndSettle();
        }
        expect(active, switching ? 'Ronda Regular' : 'Ronda Family');
        await tester.tap(
          find.text(switching ? 'Confirm plan' : 'Confirm cancellation'),
        );
        await tester.pumpAndSettle();
        expect(find.text('Open plans'), findsOneWidget);
        expect(active, switching ? 'Ronda Family' : null);
        expect(tester.takeException(), isNull);
      }
    },
  );
}
