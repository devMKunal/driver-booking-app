import 'package:driver_booking/core/domain/place.dart';
import 'package:driver_booking/core/domain/trip_status.dart';
import 'package:driver_booking/features/tracking/domain/assigned_driver.dart';
import 'package:driver_booking/features/tracking/domain/driver_location.dart';
import 'package:driver_booking/features/tracking/domain/tracked_trip.dart';

const fixtureToken = 'tok_abcdefghijklmnopqrstuvwxyz123';
const fixtureDriver = AssignedDriver(name: 'Ramesh', phone: '+919999900001', vehicleNumber: 'MH12 AB 1234');

TrackedTrip fixtureTrip(TripStatus status, {DriverLocation? location}) => TrackedTrip(
  reference: 'DRV-4821',
  trackingToken: fixtureToken,
  status: status,
  pickup: const Place(lat: 18.5289, lng: 73.8744, label: 'Pune Station'),
  drop: const Place(lat: 18.5793, lng: 73.9089, label: 'Pune Airport'),
  pickupAt: DateTime.utc(2026, 12, 1, 5, 30),
  driver: status == TripStatus.requested ? null : fixtureDriver,
  lastLocation: location,
);

DriverLocation fixtureLocation(DateTime at) => DriverLocation(lat: 18.53, lng: 73.87, updatedAt: at);
