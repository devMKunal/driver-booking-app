import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart' hide Result;

import '../../../core/domain/trip_status.dart';
import '../../../core/error/failure.dart';
import '../../../core/error/firebase_failures.dart';
import '../../../core/result.dart';
import '../domain/driver_trip.dart';
import '../domain/status_change.dart';
import '../domain/trips_repository.dart';
import 'driver_trip_dto.dart';

class FirebaseTripsRepository implements TripsRepository {
  FirebaseTripsRepository(this._firestore, this._functions);

  final FirebaseFirestore _firestore;
  final FirebaseFunctions _functions;

  @override
  Stream<Result<List<DriverTrip>>> watchMyTrips(String driverId) async* {
    // The rules only allow this list query when it filters on your own driverId.
    final query = _firestore.collection('bookings').where('driverId', isEqualTo: driverId).orderBy('pickupAt');
    try {
      await for (final snap in query.snapshots(includeMetadataChanges: true)) {
        // Offline with an empty cache this comes back as "no trips" straight
        // away, which would show the empty state to a driver who has trips.
        // Wait for the server instead; the bloc times out if it never answers.
        if (snap.metadata.isFromCache && snap.docs.isEmpty) continue;
        try {
          yield Ok([for (final doc in snap.docs) driverTripFromDoc(doc.id, doc.data())]);
        } on FormatException {
          yield const Err(ServerFailure("One of your trips has data the app can't read."));
        }
      }
    } on FirebaseException catch (e) {
      yield Err(failureFromFirestore(e));
    }
  }

  @override
  Future<Result<StatusChange>> updateStatus(String bookingId, TripStatus status) async {
    try {
      final callable = _functions.httpsCallable(
        'updateTripStatus',
        options: HttpsCallableOptions(timeout: const Duration(seconds: 20)),
      );
      final result = await callable.call<Object?>({'bookingId': bookingId, 'status': status.wire});
      return Ok(statusChangeFromJson(result.data));
    } on FirebaseFunctionsException catch (e) {
      return Err(failureFromFunctions(e));
    } on FormatException {
      return const Err(ServerFailure('The status probably changed, but the reply was odd. The list will catch up.'));
    } on Exception {
      return const Err(NetworkFailure());
    }
  }
}
