import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/error/failure.dart';
import '../../../core/error/firebase_failures.dart';
import '../../../core/result.dart';
import '../domain/tracked_trip.dart';
import '../domain/tracking_token.dart';
import '../domain/tracking_repository.dart';
import 'tracking_dto.dart';

class FirebaseTrackingRepository implements TrackingRepository {
  FirebaseTrackingRepository(this._firestore, this._prefs);

  static const _lastTokenKey = 'last_tracking_token';

  final FirebaseFirestore _firestore;
  final SharedPreferencesAsync _prefs;

  @override
  Stream<Result<TrackedTrip>> watch(String trackingToken) async* {
    // A token from a link can be anything, and a '/' or '..' would make an
    // invalid doc path and throw instead of reading as "not found".
    if (!isValidTrackingToken(trackingToken)) {
      yield const Err(NotFoundFailure('No booking found for this token.'));
      return;
    }
    final doc = _firestore.collection('tracking').doc(trackingToken);
    try {
      await for (final snap in doc.snapshots(includeMetadataChanges: true)) {
        final data = snap.data();
        if (data == null) {
          // Right after booking the cache can say "missing" before the server
          // answers, so only trust a miss that came from the server.
          if (snap.metadata.isFromCache) continue;
          yield const Err(NotFoundFailure('No booking found for this token.'));
          continue;
        }
        final trip = trackedTripFromDoc(trackingToken, data);
        if (trip.lastLocation case final at?) {
          debugPrint('[tracking] ${trip.driver?.name ?? 'no driver'} at ${at.lat}, ${at.lng}');
        }
        yield Ok(trip);
      }
    } on FirebaseException catch (e) {
      yield Err(failureFromFirestore(e));
    } on FormatException {
      yield const Err(ServerFailure("This booking has data the app can't read."));
    }
  }

  @override
  Future<String?> lastToken() => _prefs.getString(_lastTokenKey);

  @override
  Future<void> saveLastToken(String trackingToken) => _prefs.setString(_lastTokenKey, trackingToken);
}
