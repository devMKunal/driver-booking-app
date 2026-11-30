import 'package:equatable/equatable.dart';

class DriverProfile extends Equatable {
  const DriverProfile({required this.id, required this.name, required this.phone, required this.vehicleNumber});

  final String id;
  final String name;
  final String phone;
  final String vehicleNumber;

  @override
  List<Object?> get props => [id, name, phone, vehicleNumber];
}
