import 'package:driver_booking/core/domain/trip_status.dart';
import 'package:driver_booking/features/tracking/domain/tracking_token.dart';
import 'package:flutter_test/flutter_test.dart';

import '../tracking_fixture.dart';

void main() {
  final sentAt = DateTime.utc(2026, 12, 1, 5, 40);
  final location = fixtureLocation(sentAt);

  group('driver marker', () {
    test('hidden before on_the_way even if a point exists', () {
      for (final status in [TripStatus.requested, TripStatus.driverAssigned]) {
        expect(fixtureTrip(status, location: location).visibleDriverLocation, isNull, reason: status.wire);
      }
    });

    test('shown while the trip is active', () {
      for (final status in [TripStatus.onTheWay, TripStatus.arrivedAtPickup, TripStatus.tripStarted]) {
        expect(fixtureTrip(status, location: location).visibleDriverLocation, location, reason: status.wire);
      }
    });

    test('hidden after completion', () {
      expect(fixtureTrip(TripStatus.completed, location: location).visibleDriverLocation, isNull);
    });
  });

  group('staleness', () {
    final trip = fixtureTrip(TripStatus.onTheWay, location: location);

    test('fresh at exactly 30 s, stale after', () {
      expect(trip.isLocationStale(sentAt.add(const Duration(seconds: 30))), isFalse);
      expect(trip.isLocationStale(sentAt.add(const Duration(seconds: 31))), isTrue);
    });

    test('phone clock behind the server reads as zero, not negative', () {
      expect(trip.locationAge(sentAt.subtract(const Duration(seconds: 5))), Duration.zero);
    });

    test('no point yet means no age and no warning', () {
      final noPoint = fixtureTrip(TripStatus.onTheWay);
      expect(noPoint.locationAge(sentAt), isNull);
      expect(noPoint.isLocationStale(sentAt), isFalse);
    });
  });

  group('pasted text', () {
    test('pulls the token out of the shared message', () {
      expect(extractTrackingToken('Driver booking DRV-7KQ2MX\nTracking token: $fixtureToken'), fixtureToken);
    });

    test('keeps a bare token as it is, trimmed', () {
      expect(extractTrackingToken('  $fixtureToken\n'), fixtureToken);
    });

    test('leaves other text alone so the field can show the error', () {
      expect(extractTrackingToken('hello'), 'hello');
    });
  });

  group('tracking token', () {
    test('accepts a real token with spaces around it', () {
      expect(trackingTokenError('  $fixtureToken \n'), isNull);
    });

    test('rejects empty, short and path-like input', () {
      expect(trackingTokenError(''), isNotNull);
      expect(trackingTokenError('abc'), isNotNull);
      expect(trackingTokenError('tracking/abcdefghijklmnopqrstu'), isNotNull);
      expect(isValidTrackingToken('..'), isFalse);
    });
  });
}
