import 'package:driver_booking/core/domain/trip_status.dart';
import 'package:flutter_test/flutter_test.dart';

import '../trip_fixture.dart';

void main() {
  test('the driver steps go assigned, on the way, arrived, started, completed', () {
    final steps = <TripStatus?>[];
    TripStatus? status = TripStatus.driverAssigned;
    while (status != null) {
      steps.add(status);
      status = trip('a', status).nextStatus;
    }
    expect(steps, [
      TripStatus.driverAssigned,
      TripStatus.onTheWay,
      TripStatus.arrivedAtPickup,
      TripStatus.tripStarted,
      TripStatus.completed,
    ]);
  });

  test('a requested booking has no driver action', () {
    expect(trip('a', TripStatus.requested).nextStatus, isNull);
  });

  test('navigate goes to pickup until the trip starts, then to drop', () {
    final pickup = trip('a', TripStatus.onTheWay).pickup;
    final drop = trip('a', TripStatus.onTheWay).drop;
    expect(trip('a', TripStatus.driverAssigned).navigationTarget, pickup);
    expect(trip('a', TripStatus.arrivedAtPickup).navigationTarget, pickup);
    expect(trip('a', TripStatus.tripStarted).navigationTarget, drop);
    expect(trip('a', TripStatus.completed).navigationTarget, isNull);
  });
}
