import '../../../core/result.dart';
import 'driver_position.dart';

abstract interface class LocationRepository {
  /// Fails with a ConflictFailure once the trip is no longer active.
  Future<Result<void>> push(String bookingId, DriverPosition position);
}
