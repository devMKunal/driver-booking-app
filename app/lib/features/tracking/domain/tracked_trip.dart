import 'package:equatable/equatable.dart';

import '../../../core/domain/place.dart';
import '../../../core/domain/trip_status.dart';
import 'assigned_driver.dart';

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
  });

  final String reference;
  final String trackingToken;
  final TripStatus status;
  final Place pickup;
  final Place drop;
  final DateTime pickupAt;
  final AssignedDriver? driver;

  bool get isWaitingForDriver => status == TripStatus.requested;

  @override
  List<Object?> get props => [reference, trackingToken, status, pickup, drop, pickupAt, driver];
}
