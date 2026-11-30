import 'package:equatable/equatable.dart';

class DriverPosition extends Equatable {
  const DriverPosition({required this.lat, required this.lng, this.accuracy, this.fixedAt});

  final double lat;
  final double lng;

  /// Metres, as the phone reports it.
  final double? accuracy;

  /// When the phone got this fix. Only used to spot the same fix coming in
  /// twice, never compared with the clock, since GPS time and phone time can differ.
  final DateTime? fixedAt;

  @override
  List<Object?> get props => [lat, lng, accuracy, fixedAt];
}
