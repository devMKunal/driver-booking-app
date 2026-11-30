import 'package:equatable/equatable.dart';

class AssignedDriver extends Equatable {
  const AssignedDriver({required this.name, required this.phone, required this.vehicleNumber});

  final String name;
  final String phone;
  final String vehicleNumber;

  @override
  List<Object?> get props => [name, phone, vehicleNumber];
}
