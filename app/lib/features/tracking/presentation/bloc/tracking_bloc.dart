import 'dart:async';

import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/error/failure.dart';
import '../../../../core/result.dart';
import '../../domain/tracked_trip.dart';
import '../../domain/tracking_repository.dart';

part 'tracking_event.dart';
part 'tracking_state.dart';

typedef Clock = DateTime Function();

class TrackingBloc extends Bloc<TrackingEvent, TrackingState> {
  TrackingBloc(this._repository, {Clock? clock, Stream<void> Function()? ticker})
    : _clock = clock ?? DateTime.now,
      _ticker = ticker ?? (() => Stream<void>.periodic(const Duration(seconds: 1))),
      super(const TrackingState()) {
    on<TrackingStarted>(_onStarted);
    on<TrackingLastBookingRequested>(_onLastBookingRequested);
    on<TrackingRetried>(_onRetried);
    on<_TrackingUpdated>(_onUpdated);
    on<_TrackingTicked>(_onTicked);
  }

  final TrackingRepository _repository;
  final Clock _clock;
  final Stream<void> Function() _ticker;
  StreamSubscription<Result<TrackedTrip>>? _subscription;
  StreamSubscription<void>? _tickSubscription;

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
    final now = _clock();
    switch (event.result) {
      case Ok(:final value):
        emit(TrackingState(view: TrackingView.ready, trackingToken: token, trip: value, now: now));
      case Err(failure: NotFoundFailure(:final message)):
        emit(TrackingState(view: TrackingView.notFound, trackingToken: token, message: message));
      case Err(:final failure):
        emit(
          TrackingState(
            view: TrackingView.failure,
            trackingToken: token,
            trip: state.trip,
            message: failure.message,
            now: now,
          ),
        );
    }
    _syncTicker();
  }

  void _onTicked(_TrackingTicked event, Emitter<TrackingState> emit) {
    if (state.trip == null) return;
    emit(state.withNow(_clock()));
  }

  void _listen(String token) {
    _subscription?.cancel();
    _subscription = _repository.watch(token).listen((result) => add(_TrackingUpdated(result)));
  }

  // "Updated X ago" only matters while the driver is moving, so the clock
  // only ticks then. A stream error keeps it going on purpose: the age keeps
  // growing and the stale warning shows up on its own.
  void _syncTicker() {
    final needsTicks = state.trip?.tracksDriver ?? false;
    if (needsTicks && _tickSubscription == null) {
      _tickSubscription = _ticker().listen((_) => add(const _TrackingTicked()));
    } else if (!needsTicks) {
      _tickSubscription?.cancel();
      _tickSubscription = null;
    }
  }

  @override
  Future<void> close() async {
    await _subscription?.cancel();
    await _tickSubscription?.cancel();
    return super.close();
  }
}
