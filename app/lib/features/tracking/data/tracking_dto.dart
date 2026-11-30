import 'package:cloud_firestore/cloud_firestore.dart';

import '../../../core/data/json.dart';
import '../../../core/domain/trip_status.dart';
import '../domain/assigned_driver.dart';
import '../domain/tracked_trip.dart';

TrackedTrip trackedTripFromDoc(String token, Map<String, Object?> json) {
  final pickupAt = json['pickupAt'];
  if (pickupAt is! Timestamp) throw const FormatException('pickupAt is not a Timestamp');
  return TrackedTrip(
    reference: readString(json, 'reference'),
    trackingToken: token,
    status: TripStatus.fromWire(readString(json, 'status')),
    pickup: readPlace(json['pickup']),
    drop: readPlace(json['drop']),
    pickupAt: pickupAt.toDate(),
    driver: _driver(json['driver']),
  );
}

AssignedDriver? _driver(Object? raw) {
  if (raw == null) return null;
  final json = asJsonMap(raw);
  return AssignedDriver(
    name: readString(json, 'name'),
    phone: readString(json, 'phone'),
    vehicleNumber: readString(json, 'vehicleNumber'),
  );
}
