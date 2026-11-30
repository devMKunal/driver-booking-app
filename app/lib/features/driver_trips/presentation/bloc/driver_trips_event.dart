part of 'driver_trips_bloc.dart';

sealed class DriverTripsEvent extends Equatable {
  const DriverTripsEvent();

  @override
  List<Object?> get props => [];
}

final class DriverTripsWatchStarted extends DriverTripsEvent {
  const DriverTripsWatchStarted(this.driverId);
  final String driverId;

  @override
  List<Object?> get props => [driverId];
}

/// Signed out: drop the stream and the list.
final class DriverTripsCleared extends DriverTripsEvent {
  const DriverTripsCleared();
}

final class DriverTripsRetried extends DriverTripsEvent {
  const DriverTripsRetried();
}

/// The big button: move the trip to its next status.
final class DriverTripAdvanced extends DriverTripsEvent {
  const DriverTripAdvanced(this.tripId);
  final String tripId;

  @override
  List<Object?> get props => [tripId];
}

final class _DriverTripsUpdated extends DriverTripsEvent {
  const _DriverTripsUpdated(this.result);
  final Result<List<DriverTrip>> result;

  @override
  List<Object?> get props => [result];
}

final class _DriverTripsFirstLoadTimedOut extends DriverTripsEvent {
  const _DriverTripsFirstLoadTimedOut();
}
