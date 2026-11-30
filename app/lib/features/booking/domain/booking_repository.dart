import '../../../core/result.dart';
import 'booking_confirmation.dart';
import 'booking_request.dart';

abstract interface class BookingRepository {
  Future<Result<BookingConfirmation>> create(BookingRequest request);
}
