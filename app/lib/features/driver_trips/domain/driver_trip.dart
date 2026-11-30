import 'package:equatable/equatable.dart';

import '../../../core/domain/place.dart';
import '../../../core/domain/trip_status.dart';

/// A booking as the assigned driver sees it.
class DriverTrip extends Equatable {
  const DriverTrip({
    required this.id,
    required this.reference,
    required this.guestName,
    required this.guestPhone,
    required this.pickup,
    required this.drop,
    required this.pickupAt,
    required this.status,
  });

  final String id;
  final String reference;
  final String guestName;
  final String guestPhone;
  final Place pickup;
  final Place drop;
  final DateTime pickupAt;
  final TripStatus status;

  bool get isActive => status.isActive;
  bool get isCompleted => status == TripStatus.completed;

  /// The status the driver's big button moves to. Null once completed, and
  /// for "requested" since only the backend assigns a driver.
  TripStatus? get nextStatus => status == TripStatus.requested ? null : status.next;

  /// Where the Navigate button goes: pickup until the guest is on board.
  Place? get navigationTarget => switch (status) {
    TripStatus.tripStarted => drop,
    TripStatus.completed => null,
    _ => pickup,
  };

  DriverTrip withStatus(TripStatus status) => DriverTrip(
    id: id,
    reference: reference,
    guestName: guestName,
    guestPhone: guestPhone,
    pickup: pickup,
    drop: drop,
    pickupAt: pickupAt,
    status: status,
  );

  @override
  List<Object?> get props => [id, reference, guestName, guestPhone, pickup, drop, pickupAt, status];
}
