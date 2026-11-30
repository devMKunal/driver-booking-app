part of 'tracking_bloc.dart';

sealed class TrackingEvent extends Equatable {
  const TrackingEvent();

  @override
  List<Object?> get props => [];
}

/// Start watching a booking. The token also becomes "my last booking".
final class TrackingStarted extends TrackingEvent {
  const TrackingStarted(this.trackingToken);
  final String trackingToken;

  @override
  List<Object?> get props => [trackingToken];
}

/// Start watching whatever booking was opened last on this phone.
final class TrackingLastBookingRequested extends TrackingEvent {
  const TrackingLastBookingRequested();
}

final class TrackingRetried extends TrackingEvent {
  const TrackingRetried();
}

final class _TrackingUpdated extends TrackingEvent {
  const _TrackingUpdated(this.result);
  final Result<TrackedTrip> result;

  @override
  List<Object?> get props => [result];
}

final class _TrackingTicked extends TrackingEvent {
  const _TrackingTicked();
}

final class _TrackingFirstLoadTimedOut extends TrackingEvent {
  const _TrackingFirstLoadTimedOut();
}
