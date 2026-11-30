import 'dart:async';

import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/error/failure.dart';
import '../../../../core/result.dart';
import '../../domain/driver_position.dart';
import '../../domain/location_repository.dart';
import '../../domain/location_source.dart';

part 'location_sharing_event.dart';
part 'location_sharing_state.dart';

/// Sends the driver's position to pushLocation on a fixed tick while a trip
/// is active. It doesn't decide when a trip is active: the app feeds it the
/// active trip from the trips stream, which is also how sharing resumes after
/// the app was killed.
class LocationSharingBloc extends Bloc<LocationSharingEvent, LocationSharingState> {
  LocationSharingBloc(
    this._source,
    this._repository, {
    this.pushInterval = const Duration(seconds: 10),
    DateTime Function()? clock,
  }) : _clock = clock ?? DateTime.now,
       super(const LocationSharingState()) {
    on<LocationSharingTripChanged>(_onTripChanged);
    on<LocationSharingRetried>(_onRetried);
    on<LocationSharingFixRequested>(_onFixRequested);
    on<_PositionReceived>(_onPositionReceived);
    on<_PushTicked>(_onPushTicked);
    on<_AccessLost>(_onAccessLost);
  }

  final LocationSource _source;
  final LocationRepository _repository;
  final Duration pushInterval;
  final DateTime Function() _clock;

  StreamSubscription<DriverPosition>? _positions;
  Timer? _timer;
  DriverPosition? _latest;
  bool _pushing = false;

  // Bumped on every start/stop, so a slow permission check from an old
  // start can't turn sharing back on.
  int _run = 0;

  Future<void> _onTripChanged(LocationSharingTripChanged event, Emitter<LocationSharingState> emit) async {
    final bookingId = event.bookingId;
    if (bookingId == null) {
      _stop();
      emit(const LocationSharingState());
      return;
    }
    final running = state.status == LocationSharingStatus.sharing || state.status == LocationSharingStatus.starting;
    if (bookingId == state.bookingId && running) return;
    await _start(bookingId, emit);
  }

  Future<void> _onRetried(LocationSharingRetried event, Emitter<LocationSharingState> emit) async {
    final bookingId = state.bookingId;
    if (bookingId == null || !state.hasProblem) return;
    // This runs on every app resume. The permission dialog itself pauses and
    // resumes the activity, so asking again from here loops forever after a
    // denial (the My Trips flicker). Only restart if the driver already fixed
    // it in settings; asking again is the banner button's job.
    final access = await _source.checkAccess();
    if (access != LocationAccess.granted || state.bookingId != bookingId || !state.hasProblem) return;
    await _start(bookingId, emit);
  }

  Future<void> _onFixRequested(LocationSharingFixRequested event, Emitter<LocationSharingState> emit) async {
    final bookingId = state.bookingId;
    if (bookingId == null) return;
    switch (state.status) {
      case LocationSharingStatus.permissionDeniedForever:
        // Android won't show the dialog again, only settings can fix it.
        // Coming back to the app triggers a retry.
        await _source.openAppSettings();
      case LocationSharingStatus.serviceDisabled:
        await _source.openLocationSettings();
      case LocationSharingStatus.permissionDenied:
        await _start(bookingId, emit);
      default:
        break;
    }
  }

  Future<void> _start(String bookingId, Emitter<LocationSharingState> emit) async {
    _stop();
    final run = _run;
    emit(LocationSharingState(status: LocationSharingStatus.starting, bookingId: bookingId));

    final access = await _source.requestAccess();
    if (run != _run) return;
    if (access != LocationAccess.granted) {
      emit(LocationSharingState(status: _statusFor(access), bookingId: bookingId));
      return;
    }

    _positions = _source.positions().listen(
      (position) => add(_PositionReceived(position)),
      onError: (Object e) => add(_AccessLost(e is LocationAccessLost ? e.access : LocationAccess.serviceDisabled)),
    );
    _timer = Timer.periodic(pushInterval, (_) => add(const _PushTicked()));
    emit(LocationSharingState(status: LocationSharingStatus.sharing, bookingId: bookingId));
  }

  Future<void> _onPositionReceived(_PositionReceived event, Emitter<LocationSharingState> emit) async {
    _latest = event.position;
    // Send the first fix straight away so the guest sees the marker without
    // waiting a full tick. After that the timer sets the pace.
    if (state.lastSentAt == null) await _push(emit);
  }

  Future<void> _onPushTicked(_PushTicked event, Emitter<LocationSharingState> emit) => _push(emit);

  Future<void> _push(Emitter<LocationSharingState> emit) async {
    final bookingId = state.bookingId;
    final position = _latest;
    if (_pushing || !state.isSharing || bookingId == null || position == null) return;

    _pushing = true;
    final run = _run;
    final result = await _repository.push(bookingId, position);
    _pushing = false;
    if (run != _run) return;

    switch (result) {
      case Ok():
        emit(state.copyWith(lastSentAt: _clock(), pushError: () => null));
      case Err(failure: ConflictFailure() || PermissionFailure()):
        // Trip isn't active any more (or isn't ours). The trips stream will
        // catch up; no point sending more.
        _stop();
        emit(const LocationSharingState());
      case Err(:final failure):
        emit(state.copyWith(pushError: () => failure.message));
    }
  }

  void _onAccessLost(_AccessLost event, Emitter<LocationSharingState> emit) {
    final bookingId = state.bookingId;
    _stop();
    emit(LocationSharingState(status: _statusFor(event.access), bookingId: bookingId));
  }

  LocationSharingStatus _statusFor(LocationAccess access) => switch (access) {
    LocationAccess.granted => LocationSharingStatus.sharing,
    LocationAccess.denied => LocationSharingStatus.permissionDenied,
    LocationAccess.deniedForever => LocationSharingStatus.permissionDeniedForever,
    LocationAccess.serviceDisabled => LocationSharingStatus.serviceDisabled,
  };

  void _stop() {
    _run++;
    _timer?.cancel();
    _timer = null;
    // Cancelling the stream is what takes the foreground notification down.
    _positions?.cancel();
    _positions = null;
    _latest = null;
    _pushing = false;
  }

  @override
  Future<void> close() {
    _stop();
    return super.close();
  }
}
