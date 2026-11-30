import 'package:driver_booking/core/domain/place.dart';
import 'package:driver_booking/core/domain/trip_status.dart';
import 'package:driver_booking/features/driver_trips/domain/driver_trip.dart';

DriverTrip trip(String id, TripStatus status) => DriverTrip(
  id: id,
  reference: 'DRV-$id',
  guestName: 'Priya',
  guestPhone: '+919876543210',
  pickup: const Place(lat: 18.5289, lng: 73.8744, label: 'Pune Station'),
  drop: const Place(lat: 18.5793, lng: 73.9089, label: 'Pune Airport'),
  pickupAt: DateTime(2026, 12, 1, 11),
  status: status,
);
