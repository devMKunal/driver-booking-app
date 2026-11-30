import 'dart:async';

import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/error/failure.dart';
import '../../../../core/result.dart';
import '../../domain/tracked_trip.dart';
import '../../domain/tracking_repository.dart';

part 'tracking_event.dart';
part 'tracking_state.dart';

class TrackingBloc extends Bloc<TrackingEvent, TrackingState> {
  TrackingBloc(this._repository) : super(const TrackingState()) {
    on<TrackingStarted>(_onStarted);
    on<TrackingLastBookingRequested>(_onLastBookingRequested);
    on<TrackingRetried>(_onRetried);
    on<_TrackingUpdated>(_onUpdated);
  }

  final TrackingRepository _repository;
  StreamSubscription<Result<TrackedTrip>>? _subscription;

  Future<void> _onStarted(TrackingStarted event, Emitter<TrackingState> emit) async {
    emit(TrackingState(trackingToken: event.trackingToken));
    _listen(event.trackingToken);
    await _repository.saveLastToken(event.trackingToken);
  }

  Future<void> _onLastBookingRequested(TrackingLastBookingRequested event, Emitter<TrackingState> emit) async {
    final token = await _repository.lastToken();
    if (token == null) {
      emit(const TrackingState(view: TrackingView.noSavedBooking));
      return;
    }
    emit(TrackingState(trackingToken: token));
    _listen(token);
  }

  void _onRetried(TrackingRetried event, Emitter<TrackingState> emit) {
    final token = state.trackingToken;
    if (token == null) return;
    if (state.trip == null) emit(TrackingState(trackingToken: token));
    _listen(token);
  }

  void _onUpdated(_TrackingUpdated event, Emitter<TrackingState> emit) {
    final token = state.trackingToken;
    switch (event.result) {
      case Ok(:final value):
        emit(TrackingState(view: TrackingView.ready, trackingToken: token, trip: value));
      case Err(failure: NotFoundFailure(:final message)):
        emit(TrackingState(view: TrackingView.notFound, trackingToken: token, message: message));
      case Err(:final failure):
        emit(
          TrackingState(view: TrackingView.failure, trackingToken: token, trip: state.trip, message: failure.message),
        );
    }
  }

  void _listen(String token) {
    _subscription?.cancel();
    _subscription = _repository.watch(token).listen((result) => add(_TrackingUpdated(result)));
  }

  @override
  Future<void> close() async {
    await _subscription?.cancel();
    return super.close();
  }
}
