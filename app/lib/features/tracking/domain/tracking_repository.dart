import '../../../core/result.dart';
import 'tracked_trip.dart';

abstract interface class TrackingRepository {
  Stream<Result<TrackedTrip>> watch(String trackingToken);

  /// Token of the last booking opened on this phone, or null.
  Future<String?> lastToken();

  Future<void> saveLastToken(String trackingToken);
}
