part of 'location_sharing_bloc.dart';

enum LocationSharingStatus { idle, starting, sharing, permissionDenied, permissionDeniedForever, serviceDisabled }

class LocationSharingState extends Equatable {
  const LocationSharingState({
    this.status = LocationSharingStatus.idle,
    this.bookingId,
    this.lastSentAt,
    this.pushError,
  });

  final LocationSharingStatus status;
  final String? bookingId;
  final DateTime? lastSentAt;

  /// Last push failed (usually no network). Sharing keeps going and retries on the next tick.
  final String? pushError;

  bool get isSharing => status == LocationSharingStatus.sharing;

  bool get hasProblem =>
      status == LocationSharingStatus.permissionDenied ||
      status == LocationSharingStatus.permissionDeniedForever ||
      status == LocationSharingStatus.serviceDisabled;

  LocationSharingState copyWith({LocationSharingStatus? status, DateTime? lastSentAt, String? Function()? pushError}) {
    return LocationSharingState(
      status: status ?? this.status,
      bookingId: bookingId,
      lastSentAt: lastSentAt ?? this.lastSentAt,
      pushError: pushError != null ? pushError() : this.pushError,
    );
  }

  @override
  List<Object?> get props => [status, bookingId, lastSentAt, pushError];
}
