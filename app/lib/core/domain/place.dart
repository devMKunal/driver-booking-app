import 'package:equatable/equatable.dart';
import 'package:latlong2/latlong.dart';

class Place extends Equatable {
  const Place({required this.lat, required this.lng, required this.label});

  final double lat;
  final double lng;
  final String label;

  LatLng get latLng => LatLng(lat, lng);

  @override
  List<Object?> get props => [lat, lng, label];
}
