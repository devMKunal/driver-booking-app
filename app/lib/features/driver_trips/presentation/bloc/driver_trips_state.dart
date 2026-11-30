part of 'driver_trips_bloc.dart';

enum DriverTripsView { idle, loading, ready, failure }

class DriverTripsState extends Equatable {
  const DriverTripsState({
    this.view = DriverTripsView.idle,
    this.driverId,
    this.trips = const [],
    this.message,
    this.updatingTripId,
    this.actionError,
    this.lastChange,
  });

  final DriverTripsView view;
  final String? driverId;
  final List<DriverTrip> trips;

  /// Stream error. With trips already loaded the list stays and this shows in a banner.
  final String? message;

  /// Trip whose status change is in flight. Its button shows a spinner.
  final String? updatingTripId;

  /// Last failed status change, for a snackbar. Cleared when the next one starts.
  final String? actionError;

  /// Last successful status change, so the screen can react to a next booking.
  final StatusChange? lastChange;

  /// The backend allows one active trip per driver, so there's at most one.
  DriverTrip? get activeTrip => trips.where((t) => t.isActive).firstOrNull;

  List<DriverTrip> get upcoming => trips.where((t) => t.status == TripStatus.driverAssigned).toList();

  List<DriverTrip> get completed => trips.where((t) => t.isCompleted).toList().reversed.toList();

  DriverTrip? tripById(String id) => trips.where((t) => t.id == id).firstOrNull;

  bool isUpdating(String tripId) => updatingTripId == tripId;

  DriverTripsState copyWith({
    DriverTripsView? view,
    List<DriverTrip>? trips,
    String? Function()? message,
    String? Function()? updatingTripId,
    String? Function()? actionError,
    StatusChange? Function()? lastChange,
  }) {
    return DriverTripsState(
      view: view ?? this.view,
      driverId: driverId,
      trips: trips ?? this.trips,
      message: message != null ? message() : this.message,
      updatingTripId: updatingTripId != null ? updatingTripId() : this.updatingTripId,
      actionError: actionError != null ? actionError() : this.actionError,
      lastChange: lastChange != null ? lastChange() : this.lastChange,
    );
  }

  @override
  List<Object?> get props => [view, driverId, trips, message, updatingTripId, actionError, lastChange];
}
