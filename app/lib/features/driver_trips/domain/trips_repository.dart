import '../../../core/domain/trip_status.dart';
import '../../../core/result.dart';
import 'driver_trip.dart';
import 'status_change.dart';

abstract interface class TripsRepository {
  /// All trips assigned to [driverId], oldest pickup first. Live.
  Stream<Result<List<DriverTrip>>> watchMyTrips(String driverId);

  Future<Result<StatusChange>> updateStatus(String bookingId, TripStatus status);
}
