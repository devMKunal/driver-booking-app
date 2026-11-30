import 'package:latlong2/latlong.dart';

import '../../../core/domain/place.dart';

enum BookingField {
  guestName('guestName'),
  guestPhone('guestPhone'),
  pickup('pickup'),
  drop('drop'),
  pickupAt('pickupAt');

  const BookingField(this.wire);

  /// Key used by createBooking in its invalid-argument details.
  final String wire;

  static BookingField? fromWire(String value) {
    for (final field in values) {
      if (field.wire == value) return field;
    }
    return null;
  }
}

/// Same rules as validateBookingInput in functions/src/domain/validation.ts.
/// If one changes, change the other.
class BookingValidator {
  BookingValidator({DateTime Function()? clock}) : _clock = clock ?? DateTime.now;

  final DateTime Function() _clock;

  static const pastGrace = Duration(minutes: 5);
  static const maxAhead = Duration(days: 30);
  static const minTripMeters = 100.0;

  static final _mobile = RegExp(r'^[6-9]\d{9}$');
  static final _separators = RegExp(r'[\s\-()]');

  /// Returns +91XXXXXXXXXX, or null if it isn't an Indian mobile number.
  static String? normalizePhone(String raw) {
    var digits = raw.replaceAll(_separators, '');
    if (digits.startsWith('+91')) {
      digits = digits.substring(3);
    } else if (digits.length == 12 && digits.startsWith('91')) {
      digits = digits.substring(2);
    } else if (digits.length == 11 && digits.startsWith('0')) {
      digits = digits.substring(1);
    }
    return _mobile.hasMatch(digits) ? '+91$digits' : null;
  }

  String? name(String value) {
    final trimmed = value.trim();
    if (trimmed.length < 2) return 'Name is required';
    if (trimmed.length > 60) return 'Name is too long';
    return null;
  }

  String? phone(String value) {
    if (value.trim().isEmpty) return 'Phone number is required';
    return normalizePhone(value) == null ? 'Enter a valid 10 digit mobile number' : null;
  }

  String? pickup(Place? value) => value == null ? 'Pick a pickup point' : null;

  String? drop(Place? pickup, Place? drop) {
    if (drop == null) return 'Pick a drop point';
    if (pickup != null && const Distance().as(LengthUnit.Meter, pickup.latLng, drop.latLng) < minTripMeters) {
      return 'Drop must be different from pickup';
    }
    return null;
  }

  String? pickupAt(DateTime? value) {
    if (value == null) return 'Pickup time is required';
    final now = _clock();
    if (value.isBefore(now.subtract(pastGrace))) return "Pickup time can't be in the past";
    if (value.isAfter(now.add(maxAhead))) return 'Pickup time must be within 30 days';
    return null;
  }

  Map<BookingField, String> validate({
    required String name,
    required String phone,
    required Place? pickup,
    required Place? drop,
    required DateTime? pickupAt,
  }) {
    final errors = <BookingField, String>{};
    void check(BookingField field, String? error) {
      if (error != null) errors[field] = error;
    }

    check(BookingField.guestName, this.name(name));
    check(BookingField.guestPhone, this.phone(phone));
    check(BookingField.pickup, this.pickup(pickup));
    check(BookingField.drop, this.drop(pickup, drop));
    check(BookingField.pickupAt, this.pickupAt(pickupAt));
    return errors;
  }
}
