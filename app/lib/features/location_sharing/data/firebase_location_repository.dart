import 'package:cloud_functions/cloud_functions.dart' hide Result;

import '../../../core/error/failure.dart';
import '../../../core/error/firebase_failures.dart';
import '../../../core/log.dart';
import '../../../core/result.dart';
import '../domain/driver_position.dart';
import '../domain/location_repository.dart';

class FirebaseLocationRepository implements LocationRepository {
  FirebaseLocationRepository(this._functions);

  final FirebaseFunctions _functions;

  @override
  Future<Result<void>> push(String bookingId, DriverPosition position) async {
    try {
      final callable = _functions.httpsCallable(
        'pushLocation',
        // Shorter than the 10 s tick so a slow call doesn't pile up behind the next one.
        options: HttpsCallableOptions(timeout: const Duration(seconds: 8)),
      );
      await callable.call<Object?>({
        'bookingId': bookingId,
        'lat': position.lat,
        'lng': position.lng,
        if (position.accuracy != null) 'accuracy': position.accuracy,
      });
      devLog('[location] sent ${position.lat}, ${position.lng} for $bookingId');
      return const Ok(null);
    } on FirebaseFunctionsException catch (e) {
      devLog('[location] push failed: ${e.code} ${e.message}');
      return Err(failureFromFunctions(e));
    } on Exception catch (e) {
      devLog('[location] push failed: $e');
      return const Err(NetworkFailure());
    }
  }
}
