part of 'driver_auth_bloc.dart';

sealed class DriverAuthEvent extends Equatable {
  const DriverAuthEvent();

  @override
  List<Object?> get props => [];
}

/// App start: pick up a driver session from last time, if there is one.
final class DriverAuthCheckRequested extends DriverAuthEvent {
  const DriverAuthCheckRequested();
}

final class DriverPhoneSubmitted extends DriverAuthEvent {
  const DriverPhoneSubmitted(this.phone);
  final String phone;

  @override
  List<Object?> get props => [phone];
}

final class DriverCodeSubmitted extends DriverAuthEvent {
  const DriverCodeSubmitted(this.code);
  final String code;

  @override
  List<Object?> get props => [code];
}

final class DriverCodeResendRequested extends DriverAuthEvent {
  const DriverCodeResendRequested();
}

/// Back from the code step to fix the number.
final class DriverPhoneEditRequested extends DriverAuthEvent {
  const DriverPhoneEditRequested();
}

/// The driver backed out of sign-in. Drops whatever request is still running
/// so the next visit starts clean.
final class DriverSignInLeft extends DriverAuthEvent {
  const DriverSignInLeft();
}

final class DriverSignOutRequested extends DriverAuthEvent {
  const DriverSignOutRequested();
}
