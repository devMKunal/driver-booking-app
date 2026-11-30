part of 'driver_auth_bloc.dart';

enum DriverAuthStatus { checking, signedOut, codeSent, signedIn }

class DriverAuthState extends Equatable {
  const DriverAuthState({
    this.status = DriverAuthStatus.checking,
    this.busy = false,
    this.phone,
    this.verificationId,
    this.resendToken,
    this.driver,
    this.error,
  });

  final DriverAuthStatus status;

  /// A request is running (sending the code, checking it, linking).
  final bool busy;

  /// Normalised +91 number the code went to.
  final String? phone;
  final String? verificationId;
  final int? resendToken;
  final DriverProfile? driver;
  final String? error;

  bool get isSignedIn => status == DriverAuthStatus.signedIn && driver != null;

  DriverAuthState copyWith({
    DriverAuthStatus? status,
    bool? busy,
    String? phone,
    String? verificationId,
    int? resendToken,
    String? error,
  }) {
    return DriverAuthState(
      status: status ?? this.status,
      busy: busy ?? this.busy,
      phone: phone ?? this.phone,
      verificationId: verificationId ?? this.verificationId,
      resendToken: resendToken ?? this.resendToken,
      driver: driver,
      // Any new state without an explicit error clears the old one.
      error: error,
    );
  }

  @override
  List<Object?> get props => [status, busy, phone, verificationId, resendToken, driver, error];
}
