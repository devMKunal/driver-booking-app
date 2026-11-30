import 'package:equatable/equatable.dart';

class DriverPosition extends Equatable {
  const DriverPosition({required this.lat, required this.lng, this.accuracy});

  final double lat;
  final double lng;

  /// Metres, as the phone reports it.
  final double? accuracy;

  @override
  List<Object?> get props => [lat, lng, accuracy];
}
