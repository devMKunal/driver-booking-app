part of 'map_picker_bloc.dart';

sealed class MapPickerEvent extends Equatable {
  const MapPickerEvent();

  @override
  List<Object?> get props => [];
}

/// [initial] is the point picked earlier, if any. [hasOther] is true when the
/// other end of the trip is already set, because then the map opens on that.
final class MapPickerStarted extends MapPickerEvent {
  const MapPickerStarted({this.initial, this.hasOther = false});
  final LatLng? initial;
  final bool hasOther;

  @override
  List<Object?> get props => [initial, hasOther];
}

final class MapPickerTapped extends MapPickerEvent {
  const MapPickerTapped(this.point);
  final LatLng point;

  @override
  List<Object?> get props => [point];
}

final class MapPickerMyLocationPressed extends MapPickerEvent {
  const MapPickerMyLocationPressed();
}
