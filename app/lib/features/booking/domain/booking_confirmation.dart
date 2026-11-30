import 'package:equatable/equatable.dart';

import '../../../core/domain/trip_status.dart';

/// What createBooking hands back. Everything after this (driver, live
/// status) is read from the tracking doc by the tracking feature.
class BookingConfirmation extends Equatable {
  const BookingConfirmation({required this.reference, required this.trackingToken, required this.status});

  final String reference;
  final String trackingToken;
  final TripStatus status;

  @override
  List<Object?> get props => [reference, trackingToken, status];
}
