import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:latlong2/latlong.dart';

import '../../domain/device_location.dart';

part 'map_picker_event.dart';
part 'map_picker_state.dart';

class MapPickerBloc extends Bloc<MapPickerEvent, MapPickerState> {
  MapPickerBloc(this._location) : super(const MapPickerState()) {
    on<MapPickerStarted>(_onStarted);
    on<MapPickerTapped>(_onTapped);
    on<MapPickerMyLocationPressed>(_onMyLocationPressed);
  }

  final DeviceLocation _location;

  // The button was pressed while the lookup on open was still running. Its
  // answer then counts as the button's answer.
  bool _pressedWhileLocating = false;

  Future<void> _onStarted(MapPickerStarted event, Emitter<MapPickerState> emit) async {
    emit(MapPickerState(point: event.initial, myLocationStatus: MyLocationStatus.locating));
    final here = await _location.current();
    final pressed = _pressedWhileLocating;
    _pressedWhileLocating = false;
    if (here == null) {
      emit(
        state.copyWith(
          myLocationStatus: MyLocationStatus.unavailable,
          buttonFailures: pressed ? state.buttonFailures + 1 : null,
        ),
      );
      return;
    }
    if (pressed) {
      _emitPinnedHere(here, emit);
      return;
    }
    // Only move the map when it's still on the default spot. If the guest
    // already tapped, or the map opened on the other end of the trip, the
    // blue dot is enough.
    final stillOnDefault = state.point == null && !event.hasOther;
    emit(
      state.copyWith(
        myLocation: here,
        myLocationStatus: MyLocationStatus.found,
        camera: stillOnDefault ? here : null,
        cameraMoves: stillOnDefault ? state.cameraMoves + 1 : null,
      ),
    );
  }

  void _onTapped(MapPickerTapped event, Emitter<MapPickerState> emit) {
    emit(state.copyWith(point: event.point));
  }

  Future<void> _onMyLocationPressed(MapPickerMyLocationPressed event, Emitter<MapPickerState> emit) async {
    if (state.myLocationStatus == MyLocationStatus.locating) {
      _pressedWhileLocating = true;
      return;
    }
    emit(state.copyWith(myLocationStatus: MyLocationStatus.locating));
    // Ask again instead of reusing the dot: the guest may have moved, or
    // turned location on since the screen opened.
    final here = await _location.current();
    if (here == null) {
      emit(state.copyWith(myLocationStatus: MyLocationStatus.unavailable, buttonFailures: state.buttonFailures + 1));
      return;
    }
    _emitPinnedHere(here, emit);
  }

  void _emitPinnedHere(LatLng here, Emitter<MapPickerState> emit) {
    emit(
      state.copyWith(
        point: here,
        myLocation: here,
        myLocationStatus: MyLocationStatus.found,
        camera: here,
        cameraMoves: state.cameraMoves + 1,
      ),
    );
  }
}
