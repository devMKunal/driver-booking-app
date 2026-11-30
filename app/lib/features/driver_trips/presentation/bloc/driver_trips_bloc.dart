import 'dart:async';

import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/domain/trip_status.dart';
import '../../../../core/error/failure.dart';
import '../../../../core/result.dart';
import '../../domain/driver_trip.dart';
import '../../domain/status_change.dart';
import '../../domain/trips_repository.dart';

part 'driver_trips_event.dart';
part 'driver_trips_state.dart';

class DriverTripsBloc extends Bloc<DriverTripsEvent, DriverTripsState> {
  DriverTripsBloc(
    this._repository, {
    this.firstLoadTimeout = const Duration(seconds: 10),
    this.tapCooldown = const Duration(seconds: 1),
    DateTime Function()? clock,
  }) : _clock = clock ?? DateTime.now,
       super(const DriverTripsState()) {
    on<DriverTripsWatchStarted>(_onWatchStarted);
    on<DriverTripsCleared>(_onCleared);
    on<DriverTripsRetried>(_onRetried);
    on<DriverTripAdvanced>(_onAdvanced);
    on<_DriverTripsUpdated>(_onUpdated);
    on<_DriverTripsFirstLoadTimedOut>(_onFirstLoadTimedOut);
  }

  /// Offline with nothing cached, the trips query never answers instead of
  /// failing, so after this long the screen says so.
  final Duration firstLoadTimeout;

  /// After a step goes through, the button already shows the next one. A fast
  /// second tap would move the trip again (Arrived straight to Start trip), so
  /// taps on that trip are ignored for this long.
  final Duration tapCooldown;

  final TripsRepository _repository;
  final DateTime Function() _clock;
  String? _cooldownTripId;
  DateTime? _cooldownUntil;
  StreamSubscription<Result<List<DriverTrip>>>? _subscription;
  Timer? _firstLoadTimer;

  void _onWatchStarted(DriverTripsWatchStarted event, Emitter<DriverTripsState> emit) {
    if (state.driverId == event.driverId && state.view != DriverTripsView.idle) return;
    emit(DriverTripsState(view: DriverTripsView.loading, driverId: event.driverId));
    _listen(event.driverId);
  }

  Future<void> _onCleared(DriverTripsCleared event, Emitter<DriverTripsState> emit) async {
    _firstLoadTimer?.cancel();
    await _subscription?.cancel();
    _subscription = null;
    emit(const DriverTripsState());
  }

  void _onRetried(DriverTripsRetried event, Emitter<DriverTripsState> emit) {
    final driverId = state.driverId;
    if (driverId == null) return;
    if (state.trips.isEmpty) emit(DriverTripsState(view: DriverTripsView.loading, driverId: driverId));
    _listen(driverId);
  }

  void _onUpdated(_DriverTripsUpdated event, Emitter<DriverTripsState> emit) {
    _firstLoadTimer?.cancel();
    switch (event.result) {
      case Ok(value: final trips):
        emit(state.copyWith(view: DriverTripsView.ready, trips: trips, message: () => null));
      case Err(:final failure):
        emit(state.copyWith(view: DriverTripsView.failure, message: () => failure.message));
    }
  }

  // The stream stays open, so the list still shows up if the network comes back.
  void _onFirstLoadTimedOut(_DriverTripsFirstLoadTimedOut event, Emitter<DriverTripsState> emit) {
    if (state.view != DriverTripsView.loading) return;
    emit(state.copyWith(view: DriverTripsView.failure, message: () => const NetworkFailure().message));
  }

  Future<void> _onAdvanced(DriverTripAdvanced event, Emitter<DriverTripsState> emit) async {
    if (state.updatingTripId != null || _coolingDown(event.tripId)) return;
    final trip = state.tripById(event.tripId);
    final next = trip?.nextStatus;
    if (trip == null || next == null) return;

    final active = state.activeTrip;
    if (next == TripStatus.onTheWay && active != null && active.id != trip.id) {
      emit(state.copyWith(actionError: () => 'Finish ${active.reference} before starting another trip.'));
      return;
    }

    emit(state.copyWith(updatingTripId: () => trip.id, actionError: () => null));
    final result = await _repository.updateStatus(trip.id, next);
    switch (result) {
      case Ok(value: final change):
        _cooldownTripId = trip.id;
        _cooldownUntil = _clock().add(tapCooldown);
        emit(
          state.copyWith(
            updatingTripId: () => null,
            lastChange: () => change,
            // Show the new status right away; the stream confirms it a moment later.
            trips: [for (final t in state.trips) t.id == trip.id ? t.withStatus(change.status) : t],
          ),
        );
      case Err(:final failure):
        emit(state.copyWith(updatingTripId: () => null, actionError: () => failure.message));
    }
  }

  bool _coolingDown(String tripId) {
    final until = _cooldownUntil;
    return tripId == _cooldownTripId && until != null && _clock().isBefore(until);
  }

  void _listen(String driverId) {
    _subscription?.cancel();
    _subscription = _repository.watchMyTrips(driverId).listen((result) => add(_DriverTripsUpdated(result)));
    _firstLoadTimer?.cancel();
    if (state.trips.isEmpty) {
      _firstLoadTimer = Timer(firstLoadTimeout, () => add(const _DriverTripsFirstLoadTimedOut()));
    }
  }

  @override
  Future<void> close() async {
    _firstLoadTimer?.cancel();
    await _subscription?.cancel();
    return super.close();
  }
}
