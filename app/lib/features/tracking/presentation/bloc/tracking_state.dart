part of 'tracking_bloc.dart';

enum TrackingView { loading, ready, noSavedBooking, notFound, failure }

class TrackingState extends Equatable {
  const TrackingState({this.view = TrackingView.loading, this.trackingToken, this.trip, this.message, this.now});

  final TrackingView view;
  final String? trackingToken;
  final TrackedTrip? trip;

  /// On [TrackingView.failure] with a [trip], the screen keeps the last data
  /// and shows this in a banner.
  final String? message;

  /// Clock reading from the last update or tick. Kept in state so "updated
  /// X ago" is plain data the screen reads, and tests can pin it.
  final DateTime? now;

  Duration? get locationAge {
    final trip = this.trip;
    final now = this.now;
    if (trip == null || now == null) return null;
    return trip.locationAge(now);
  }

  bool get isLocationStale {
    final trip = this.trip;
    final now = this.now;
    return trip != null && now != null && trip.isLocationStale(now);
  }

  TrackingState withNow(DateTime now) =>
      TrackingState(view: view, trackingToken: trackingToken, trip: trip, message: message, now: now);

  @override
  List<Object?> get props => [view, trackingToken, trip, message, now];
}
