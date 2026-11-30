enum TripStatus {
  requested('requested', 'Requested'),
  driverAssigned('driver_assigned', 'Driver assigned'),
  onTheWay('on_the_way', 'On the way'),
  arrivedAtPickup('arrived_at_pickup', 'Arrived at pickup'),
  tripStarted('trip_started', 'Trip started'),
  completed('completed', 'Completed');

  const TripStatus(this.wire, this.label);

  /// The value the backend stores and expects.
  final String wire;
  final String label;

  static TripStatus fromWire(String value) {
    for (final status in values) {
      if (status.wire == value) return status;
    }
    throw FormatException('Unknown trip status: $value');
  }

  TripStatus? get next => index < values.length - 1 ? values[index + 1] : null;

  bool canMoveTo(TripStatus to) => next == to;

  bool get isActive => this == onTheWay || this == arrivedAtPickup || this == tripStarted;
}
