import '../../../core/data/json.dart';
import '../domain/driver_profile.dart';

/// linkDriver returns { driverId, driver: { name, phone, vehicleNumber } }.
DriverProfile driverProfileFromLinkResult(Object? raw) {
  final json = asJsonMap(raw);
  return driverProfileFromJson(readString(json, 'driverId'), json['driver']);
}

DriverProfile driverProfileFromJson(String id, Object? raw) {
  final json = asJsonMap(raw);
  return DriverProfile(
    id: id,
    name: readString(json, 'name'),
    phone: readString(json, 'phone'),
    vehicleNumber: readString(json, 'vehicleNumber'),
  );
}
