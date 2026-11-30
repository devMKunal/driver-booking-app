import 'package:equatable/equatable.dart';

import '../../../core/domain/place.dart';

class BookingRequest extends Equatable {
  const BookingRequest({
    required this.guestName,
    required this.guestPhone,
    required this.pickup,
    required this.drop,
    required this.pickupAt,
    required this.requestId,
  });

  final String guestName;
  final String guestPhone;
  final Place pickup;
  final Place drop;
  final DateTime pickupAt;

  /// Same value on every retry of one attempt, so the server can tell a retry
  /// from a new booking.
  final String requestId;

  @override
  List<Object?> get props => [guestName, guestPhone, pickup, drop, pickupAt, requestId];
}
