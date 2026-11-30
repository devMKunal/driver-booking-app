import 'package:driver_booking/core/domain/trip_status.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('wire values match the backend', () {
    expect(TripStatus.values.map((s) => s.wire), [
      'requested',
      'driver_assigned',
      'on_the_way',
      'arrived_at_pickup',
      'trip_started',
      'completed',
    ]);
    expect(TripStatus.fromWire('on_the_way'), TripStatus.onTheWay);
    expect(() => TripStatus.fromWire('cancelled'), throwsFormatException);
  });

  test('only the next step is allowed', () {
    expect(TripStatus.driverAssigned.canMoveTo(TripStatus.onTheWay), isTrue);
    expect(TripStatus.driverAssigned.canMoveTo(TripStatus.tripStarted), isFalse);
    expect(TripStatus.onTheWay.canMoveTo(TripStatus.driverAssigned), isFalse);
    expect(TripStatus.completed.next, isNull);
  });

  test('active means the driver is out on the trip', () {
    expect(TripStatus.values.where((s) => s.isActive), [
      TripStatus.onTheWay,
      TripStatus.arrivedAtPickup,
      TripStatus.tripStarted,
    ]);
  });
}
