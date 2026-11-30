import 'package:equatable/equatable.dart';
import 'package:latlong2/latlong.dart';

/// Last point the driver's phone sent, from tracking.lastLocation and lastUpdatedAt.
class DriverLocation extends Equatable {
  const DriverLocation({required this.lat, required this.lng, required this.updatedAt});

  final double lat;
  final double lng;
  final DateTime updatedAt;

  LatLng get latLng => LatLng(lat, lng);

  @override
  List<Object?> get props => [lat, lng, updatedAt];
}
