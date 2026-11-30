import 'package:equatable/equatable.dart';

import '../../../core/domain/place.dart';

class BookingRequest extends Equatable {
  const BookingRequest({
    required this.guestName,
    required this.guestPhone,
    required this.pickup,
    required this.drop,
    required this.pickupAt,
  });

  final String guestName;
  final String guestPhone;
  final Place pickup;
  final Place drop;
  final DateTime pickupAt;

  @override
  List<Object?> get props => [guestName, guestPhone, pickup, drop, pickupAt];
}
