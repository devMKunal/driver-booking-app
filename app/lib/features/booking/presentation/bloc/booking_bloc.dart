import 'dart:convert';
import 'dart:math';

import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/domain/place.dart';
import '../../../../core/error/failure.dart';
import '../../../../core/result.dart';
import '../../domain/booking_confirmation.dart';
import '../../domain/booking_repository.dart';
import '../../domain/booking_request.dart';
import '../../domain/booking_validator.dart';

part 'booking_event.dart';
part 'booking_state.dart';

class BookingBloc extends Bloc<BookingEvent, BookingState> {
  BookingBloc(this._repository, this._validator, {String Function()? newRequestId})
    : _newRequestId = newRequestId ?? randomRequestId,
      super(const BookingState()) {
    on<BookingNameChanged>((event, emit) => _update(emit, state.copyWith(name: event.name)));
    on<BookingPhoneChanged>((event, emit) => _update(emit, state.copyWith(phone: event.phone)));
    on<BookingPickupChanged>((event, emit) => _update(emit, state.copyWith(pickup: event.place)));
    on<BookingDropChanged>((event, emit) => _update(emit, state.copyWith(drop: event.place)));
    on<BookingPickupAtChanged>((event, emit) => _update(emit, state.copyWith(pickupAt: event.pickupAt)));
    on<BookingSubmitted>(_onSubmitted);
  }

  final BookingRepository _repository;
  final BookingValidator _validator;
  final String Function() _newRequestId;

  static final _random = Random.secure();

  // 16 random bytes, 22 url-safe chars. The server only accepts ids it can't
  // guess, because a replay returns the tracking token.
  static String randomRequestId() =>
      base64UrlEncode(List<int>.generate(16, (_) => _random.nextInt(256))).replaceAll('=', '');

  Future<void> _onSubmitted(BookingSubmitted event, Emitter<BookingState> emit) async {
    // A double tap would otherwise create two bookings.
    if (state.isSubmitting) return;

    final errors = _validate(state);
    if (errors.isNotEmpty) {
      emit(state.copyWith(errors: errors, showErrors: true, submitStatus: SubmitStatus.idle, submitError: () => null));
      return;
    }

    // A timeout doesn't mean the booking wasn't made, so a retry of the same
    // form sends the same id and the server hands back the first booking.
    final requestId = state.requestId ?? _newRequestId();
    emit(state.copyWith(submitStatus: SubmitStatus.submitting, submitError: () => null, requestId: () => requestId));

    final request = BookingRequest(
      guestName: state.name.trim(),
      guestPhone: BookingValidator.normalizePhone(state.phone)!,
      pickup: state.pickup!,
      drop: state.drop!,
      pickupAt: state.pickupAt!,
      requestId: requestId,
    );

    switch (await _repository.create(request)) {
      case Ok(:final value):
        emit(state.copyWith(submitStatus: SubmitStatus.success, confirmation: value));
      case Err(failure: ValidationFailure(:final fields, :final message)):
        final serverErrors = {for (final entry in fields.entries) ?BookingField.fromWire(entry.key): entry.value};
        emit(
          state.copyWith(
            errors: {...state.errors, ...serverErrors},
            showErrors: true,
            submitStatus: SubmitStatus.failure,
            submitError: () => serverErrors.isEmpty ? message : null,
          ),
        );
      case Err(:final failure):
        emit(state.copyWith(submitStatus: SubmitStatus.failure, submitError: () => failure.message));
    }
  }

  void _update(Emitter<BookingState> emit, BookingState next) {
    emit(
      next.copyWith(
        errors: _validate(next),
        submitStatus: SubmitStatus.idle,
        submitError: () => null,
        requestId: () => null,
      ),
    );
  }

  Map<BookingField, String> _validate(BookingState s) =>
      _validator.validate(name: s.name, phone: s.phone, pickup: s.pickup, drop: s.drop, pickupAt: s.pickupAt);
}
