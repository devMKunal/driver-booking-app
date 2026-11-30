import 'package:driver_booking/app/theme.dart';
import 'package:driver_booking/core/domain/trip_status.dart';
import 'package:driver_booking/features/driver_trips/presentation/widgets/trip_action_button.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  Future<void> pump(
    WidgetTester tester, {
    required TripStatus next,
    bool busy = false,
    String? blockedReason,
    VoidCallback? onPressed,
  }) {
    return tester.pumpWidget(
      MaterialApp(
        theme: buildTheme(),
        home: Scaffold(
          body: TripActionButton(next: next, busy: busy, blockedReason: blockedReason, onPressed: onPressed ?? () {}),
        ),
      ),
    );
  }

  FilledButton button(WidgetTester tester) =>
      tester.widget<FilledButton>(find.byWidgetPredicate((w) => w is FilledButton));

  testWidgets('shows one label per step', (tester) async {
    const labels = {
      TripStatus.onTheWay: 'Start',
      TripStatus.arrivedAtPickup: 'Arrived',
      TripStatus.tripStarted: 'Start trip',
      TripStatus.completed: 'Complete',
    };
    for (final MapEntry(key: next, value: label) in labels.entries) {
      await pump(tester, next: next);
      expect(find.text(label), findsOneWidget, reason: next.wire);
    }
  });

  testWidgets('is big enough to hit while driving', (tester) async {
    await pump(tester, next: TripStatus.onTheWay);
    expect(tester.getSize(find.byWidgetPredicate((w) => w is FilledButton)).height, greaterThanOrEqualTo(64));
  });

  testWidgets('tap calls back', (tester) async {
    var taps = 0;
    await pump(tester, next: TripStatus.arrivedAtPickup, onPressed: () => taps++);
    await tester.tap(find.text('Arrived'));
    expect(taps, 1);
  });

  testWidgets('disabled with the reason shown when blocked', (tester) async {
    await pump(tester, next: TripStatus.onTheWay, blockedReason: 'Finish DRV-1001 first.');
    expect(find.text('Finish DRV-1001 first.'), findsOneWidget);
    expect(button(tester).onPressed, isNull);
  });

  testWidgets('disabled with a spinner while the update is in flight', (tester) async {
    await pump(tester, next: TripStatus.completed, busy: true);
    expect(button(tester).onPressed, isNull);
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
  });
}
