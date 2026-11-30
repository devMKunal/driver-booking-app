import 'package:equatable/equatable.dart';

import '../../../core/domain/trip_status.dart';

/// What updateTripStatus answered.
class StatusChange extends Equatable {
  const StatusChange({required this.bookingId, required this.status, required this.changed, this.nextBookingId});

  final String bookingId;
  final TripStatus status;

  /// False when the trip was already in [status], e.g. a retry after a timeout.
  final bool changed;

  /// Set when completing freed the driver and a waiting booking was given to them.
  final String? nextBookingId;

  @override
  List<Object?> get props => [bookingId, status, changed, nextBookingId];
}
