import 'package:cloud_functions/cloud_functions.dart' hide Result;

import '../../../core/error/failure.dart';
import '../../../core/error/firebase_failures.dart';
import '../../../core/result.dart';
import '../domain/booking_confirmation.dart';
import '../domain/booking_repository.dart';
import '../domain/booking_request.dart';
import 'booking_dto.dart';

class FirebaseBookingRepository implements BookingRepository {
  FirebaseBookingRepository(this._functions);

  final FirebaseFunctions _functions;

  @override
  Future<Result<BookingConfirmation>> create(BookingRequest request) async {
    try {
      final callable = _functions.httpsCallable(
        'createBooking',
        options: HttpsCallableOptions(timeout: const Duration(seconds: 20)),
      );
      final result = await callable.call<Object?>(bookingRequestToJson(request));
      return Ok(bookingConfirmationFromJson(result.data));
    } on FirebaseFunctionsException catch (e) {
      return Err(failureFromFunctions(e));
    } on FormatException {
      return const Err(ServerFailure('The booking went through but the reply was odd. Check "Track my last booking".'));
    } on Exception {
      return const Err(NetworkFailure());
    }
  }
}
