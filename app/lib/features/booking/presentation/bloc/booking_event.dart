part of 'booking_bloc.dart';

sealed class BookingEvent extends Equatable {
  const BookingEvent();

  @override
  List<Object?> get props => [];
}

final class BookingNameChanged extends BookingEvent {
  const BookingNameChanged(this.name);
  final String name;

  @override
  List<Object?> get props => [name];
}

final class BookingPhoneChanged extends BookingEvent {
  const BookingPhoneChanged(this.phone);
  final String phone;

  @override
  List<Object?> get props => [phone];
}

final class BookingPickupChanged extends BookingEvent {
  const BookingPickupChanged(this.place);
  final Place place;

  @override
  List<Object?> get props => [place];
}

final class BookingDropChanged extends BookingEvent {
  const BookingDropChanged(this.place);
  final Place place;

  @override
  List<Object?> get props => [place];
}

final class BookingPickupAtChanged extends BookingEvent {
  const BookingPickupAtChanged(this.pickupAt);
  final DateTime pickupAt;

  @override
  List<Object?> get props => [pickupAt];
}

final class BookingSubmitted extends BookingEvent {
  const BookingSubmitted();
}
