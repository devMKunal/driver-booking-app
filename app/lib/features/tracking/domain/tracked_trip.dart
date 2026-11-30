import 'package:equatable/equatable.dart';

import '../../../core/domain/place.dart';
import '../../../core/domain/trip_status.dart';
import 'assigned_driver.dart';
import 'driver_location.dart';

/// The guest's view of a booking, read from tracking/{token}.
class TrackedTrip extends Equatable {
  const TrackedTrip({
    required this.reference,
    required this.trackingToken,
    required this.status,
    required this.pickup,
    required this.drop,
    required this.pickupAt,
    this.driver,
    this.lastLocation,
  });

  /// The driver app pushes every 10 s, so 30 s without a point means
  /// something is off (no signal, app killed, permission pulled).
  static const staleAfter = Duration(seconds: 30);

  final String reference;
  final String trackingToken;
  final TripStatus status;
  final Place pickup;
  final Place drop;
  final DateTime pickupAt;
  final AssignedDriver? driver;
  final DriverLocation? lastLocation;

  bool get isWaitingForDriver => status == TripStatus.requested;

  bool get isCompleted => status == TripStatus.completed;

  /// Only while the driver is actually moving for this trip. Before
  /// on_the_way the map shows pins only, and after completion the marker goes
  /// away even though lastLocation is still in the doc.
  bool get tracksDriver => status.isActive;

  DriverLocation? get visibleDriverLocation => tracksDriver ? lastLocation : null;

  /// Time since the last point. Clamped at zero because the server clock and
  /// the phone clock never agree exactly.
  Duration? locationAge(DateTime now) {
    final location = visibleDriverLocation;
    if (location == null) return null;
    final age = now.difference(location.updatedAt);
    return age.isNegative ? Duration.zero : age;
  }

  bool isLocationStale(DateTime now) {
    final age = locationAge(now);
    return age != null && age > staleAfter;
  }

  @override
  List<Object?> get props => [reference, trackingToken, status, pickup, drop, pickupAt, driver, lastLocation];
}
