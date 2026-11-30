import '../../../core/data/json.dart';
import '../../../core/domain/place.dart';
import '../../../core/domain/trip_status.dart';
import '../domain/booking_confirmation.dart';
import '../domain/booking_request.dart';

Map<String, Object?> bookingRequestToJson(BookingRequest r) => {
  'guestName': r.guestName.trim(),
  'guestPhone': r.guestPhone,
  'pickup': _placeToJson(r.pickup),
  'drop': _placeToJson(r.drop),
  'pickupAt': r.pickupAt.millisecondsSinceEpoch,
  'requestId': r.requestId,
};

BookingConfirmation bookingConfirmationFromJson(Object? raw) {
  final json = asJsonMap(raw);
  return BookingConfirmation(
    reference: readString(json, 'reference'),
    trackingToken: readString(json, 'trackingToken'),
    status: TripStatus.fromWire(readString(json, 'status')),
  );
}

Map<String, Object?> _placeToJson(Place p) => {'lat': p.lat, 'lng': p.lng, 'label': p.label};
