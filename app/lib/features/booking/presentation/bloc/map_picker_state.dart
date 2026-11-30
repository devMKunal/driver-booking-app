part of 'map_picker_bloc.dart';

enum MyLocationStatus { idle, locating, found, unavailable }

class MapPickerState extends Equatable {
  const MapPickerState({
    this.point,
    this.myLocation,
    this.myLocationStatus = MyLocationStatus.idle,
    this.camera,
    this.cameraMoves = 0,
    this.buttonFailures = 0,
  });

  /// The pin the guest is about to confirm.
  final LatLng? point;

  /// The blue dot. Set once the phone's location comes back.
  final LatLng? myLocation;

  final MyLocationStatus myLocationStatus;

  /// Where the map should move to. [cameraMoves] goes up on every request, so
  /// asking for the same spot twice still moves the map back after a pan.
  final LatLng? camera;
  final int cameraMoves;

  /// Goes up each time the "my location" button comes back empty, so the
  /// screen can say so. A failed lookup on open stays quiet.
  final int buttonFailures;

  MapPickerState copyWith({
    LatLng? point,
    LatLng? myLocation,
    MyLocationStatus? myLocationStatus,
    LatLng? camera,
    int? cameraMoves,
    int? buttonFailures,
  }) {
    return MapPickerState(
      point: point ?? this.point,
      myLocation: myLocation ?? this.myLocation,
      myLocationStatus: myLocationStatus ?? this.myLocationStatus,
      camera: camera ?? this.camera,
      cameraMoves: cameraMoves ?? this.cameraMoves,
      buttonFailures: buttonFailures ?? this.buttonFailures,
    );
  }

  @override
  List<Object?> get props => [point, myLocation, myLocationStatus, camera, cameraMoves, buttonFailures];
}
