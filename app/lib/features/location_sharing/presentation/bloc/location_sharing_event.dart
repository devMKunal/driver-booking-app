part of 'location_sharing_bloc.dart';

sealed class LocationSharingEvent extends Equatable {
  const LocationSharingEvent();

  @override
  List<Object?> get props => [];
}

/// The driver's active trip changed. Null means no active trip, so stop.
final class LocationSharingTripChanged extends LocationSharingEvent {
  const LocationSharingTripChanged(this.bookingId);
  final String? bookingId;

  @override
  List<Object?> get props => [bookingId];
}

/// Try again after a permission or GPS problem, e.g. back from settings.
final class LocationSharingRetried extends LocationSharingEvent {
  const LocationSharingRetried();
}

/// The button on the permission banner: asks again, or opens the right settings page.
final class LocationSharingFixRequested extends LocationSharingEvent {
  const LocationSharingFixRequested();
}

final class _PositionReceived extends LocationSharingEvent {
  const _PositionReceived(this.position);
  final DriverPosition position;

  @override
  List<Object?> get props => [position];
}

final class _PushTicked extends LocationSharingEvent {
  const _PushTicked();
}

final class _AccessLost extends LocationSharingEvent {
  const _AccessLost(this.access);
  final LocationAccess access;

  @override
  List<Object?> get props => [access];
}
