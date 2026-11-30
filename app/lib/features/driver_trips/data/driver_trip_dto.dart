import 'package:cloud_firestore/cloud_firestore.dart';

import '../../../core/data/json.dart';
import '../../../core/domain/trip_status.dart';
import '../domain/driver_trip.dart';
import '../domain/status_change.dart';

DriverTrip driverTripFromDoc(String id, Map<String, Object?> json) {
  final pickupAt = json['pickupAt'];
  if (pickupAt is! Timestamp) throw const FormatException('pickupAt is not a Timestamp');
  return DriverTrip(
    id: id,
    reference: readString(json, 'reference'),
    guestName: readString(json, 'guestName'),
    guestPhone: readString(json, 'guestPhone'),
    pickup: readPlace(json['pickup']),
    drop: readPlace(json['drop']),
    pickupAt: pickupAt.toDate(),
    status: TripStatus.fromWire(readString(json, 'status')),
  );
}

StatusChange statusChangeFromJson(Object? raw) {
  final json = asJsonMap(raw);
  final next = json['nextBookingId'];
  return StatusChange(
    bookingId: readString(json, 'bookingId'),
    status: TripStatus.fromWire(readString(json, 'status')),
    changed: json['changed'] == true,
    nextBookingId: next is String ? next : null,
  );
}
