import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/result.dart';
import '../../../booking/domain/booking_validator.dart';
import '../../domain/driver_auth_repository.dart';
import '../../domain/driver_profile.dart';

part 'driver_auth_event.dart';
part 'driver_auth_state.dart';

class DriverAuthBloc extends Bloc<DriverAuthEvent, DriverAuthState> {
  DriverAuthBloc(this._repository) : super(const DriverAuthState()) {
    on<DriverAuthCheckRequested>(_onCheckRequested);
    on<DriverPhoneSubmitted>(_onPhoneSubmitted);
    on<DriverCodeSubmitted>(_onCodeSubmitted);
    on<DriverCodeResendRequested>(_onResendRequested);
    on<DriverPhoneEditRequested>(_onPhoneEditRequested);
    on<DriverSignInLeft>(_onSignInLeft);
    on<DriverSignOutRequested>(_onSignOutRequested);
  }

  final DriverAuthRepository _repository;

  static final _code = RegExp(r'^\d{6}$');

  // This bloc lives as long as the app, so a sign-in the driver walked away
  // from can still finish later. Every request remembers the attempt it
  // started in and drops its result if the driver left since then.
  int _attempt = 0;

  // Firebase won't send a second code to the same number inside the verify
  // timeout unless it gets the resend token, and it never calls codeSent
  // either. That's the spinner after "Change number" with the same number.
  // Kept outside the state so it survives Change number and leaving the screen.
  ({String phone, int? token})? _lastCode;

  Future<void> _onCheckRequested(DriverAuthCheckRequested event, Emitter<DriverAuthState> emit) async {
    final driver = await _repository.currentDriver();
    emit(
      driver == null
          ? const DriverAuthState(status: DriverAuthStatus.signedOut)
          : DriverAuthState(status: DriverAuthStatus.signedIn, driver: driver),
    );
  }

  Future<void> _onPhoneSubmitted(DriverPhoneSubmitted event, Emitter<DriverAuthState> emit) async {
    if (state.busy) return;
    final phone = BookingValidator.normalizePhone(event.phone);
    if (phone == null) {
      emit(state.copyWith(error: 'Enter a valid 10 digit mobile number'));
      return;
    }
    emit(DriverAuthState(status: DriverAuthStatus.signedOut, busy: true, phone: phone));
    final last = _lastCode;
    await _requestCode(phone, last?.phone == phone ? last?.token : null, emit);
  }

  Future<void> _onResendRequested(DriverCodeResendRequested event, Emitter<DriverAuthState> emit) async {
    final phone = state.phone;
    if (state.busy || phone == null) return;
    emit(state.copyWith(busy: true));
    await _requestCode(phone, state.resendToken, emit);
  }

  Future<void> _requestCode(String phone, int? resendToken, Emitter<DriverAuthState> emit) async {
    final attempt = _attempt;
    final result = await _repository.requestCode(phone, resendToken: resendToken);
    if (attempt != _attempt) return;
    switch (result) {
      case Ok(value: CodeSent(:final verificationId, :final resendToken)):
        _lastCode = (phone: phone, token: resendToken ?? _lastCode?.token);
        emit(
          state.copyWith(
            status: DriverAuthStatus.codeSent,
            busy: false,
            verificationId: verificationId,
            resendToken: resendToken,
          ),
        );
      case Ok(value: AutoVerified()):
        await _link(emit);
      case Err(:final failure):
        emit(state.copyWith(busy: false, error: failure.message));
    }
  }

  Future<void> _onCodeSubmitted(DriverCodeSubmitted event, Emitter<DriverAuthState> emit) async {
    final verificationId = state.verificationId;
    if (state.busy || verificationId == null) return;
    final code = event.code.trim();
    if (!_code.hasMatch(code)) {
      emit(state.copyWith(error: 'The code is 6 digits'));
      return;
    }
    emit(state.copyWith(busy: true));
    final attempt = _attempt;
    final result = await _repository.confirmCode(verificationId: verificationId, code: code);
    if (attempt != _attempt) return;
    switch (result) {
      case Ok():
        await _link(emit);
      case Err(:final failure):
        emit(state.copyWith(busy: false, error: failure.message));
    }
  }

  Future<void> _link(Emitter<DriverAuthState> emit) async {
    final attempt = _attempt;
    final result = await _repository.linkDriver();
    if (attempt != _attempt) return;
    switch (result) {
      case Ok(value: final driver):
        emit(DriverAuthState(status: DriverAuthStatus.signedIn, phone: state.phone, driver: driver));
      case Err(:final failure):
        // The repository already signed out, so start over from the number.
        emit(DriverAuthState(status: DriverAuthStatus.signedOut, phone: state.phone, error: failure.message));
    }
  }

  void _onPhoneEditRequested(DriverPhoneEditRequested event, Emitter<DriverAuthState> emit) {
    if (state.busy) return;
    emit(DriverAuthState(status: DriverAuthStatus.signedOut, phone: state.phone));
  }

  void _onSignInLeft(DriverSignInLeft event, Emitter<DriverAuthState> emit) {
    if (state.isSignedIn || state.status == DriverAuthStatus.checking) return;
    _attempt++;
    emit(const DriverAuthState(status: DriverAuthStatus.signedOut));
  }

  Future<void> _onSignOutRequested(DriverSignOutRequested event, Emitter<DriverAuthState> emit) async {
    await _repository.signOut();
    emit(const DriverAuthState(status: DriverAuthStatus.signedOut));
  }
}
