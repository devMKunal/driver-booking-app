import 'package:driver_booking/core/domain/place.dart';
import 'package:driver_booking/features/booking/domain/booking_validator.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final now = DateTime(2026, 12, 1, 10);
  final validator = BookingValidator(clock: () => now);
  const station = Place(lat: 18.5289, lng: 73.8744, label: 'Pune Station');
  const airport = Place(lat: 18.5793, lng: 73.9089, label: 'Pune Airport');

  group('phone', () {
    test('accepts the formats people actually type', () {
      expect(BookingValidator.normalizePhone('9876543210'), '+919876543210');
      expect(BookingValidator.normalizePhone('+91 98765 43210'), '+919876543210');
      expect(BookingValidator.normalizePhone('919876543210'), '+919876543210');
      expect(BookingValidator.normalizePhone('09876543210'), '+919876543210');
    });

    test('rejects landlines, short numbers and junk', () {
      expect(BookingValidator.normalizePhone('5876543210'), isNull);
      expect(BookingValidator.normalizePhone('98765'), isNull);
      expect(BookingValidator.normalizePhone('98765abcde'), isNull);
      expect(validator.phone(''), 'Phone number is required');
    });
  });

  test('name needs at least 2 characters after trimming', () {
    expect(validator.name(' a '), isNotNull);
    expect(validator.name('Priya'), isNull);
    expect(validator.name('x' * 61), 'Name is too long');
  });

  test('drop must be at least 100 m from pickup', () {
    const almostSame = Place(lat: 18.5290, lng: 73.8745, label: 'Across the road');
    expect(validator.drop(station, almostSame), 'Drop must be different from pickup');
    expect(validator.drop(station, airport), isNull);
    expect(validator.drop(station, null), 'Pick a drop point');
  });

  test('pickup time: not in the past, within 30 days, with 5 min slack', () {
    expect(validator.pickupAt(null), 'Pickup time is required');
    expect(validator.pickupAt(now.subtract(const Duration(minutes: 3))), isNull);
    expect(validator.pickupAt(now.subtract(const Duration(minutes: 10))), "Pickup time can't be in the past");
    expect(validator.pickupAt(now.add(const Duration(days: 31))), 'Pickup time must be within 30 days');
    expect(validator.pickupAt(now.add(const Duration(hours: 2))), isNull);
  });

  test('validate returns every broken field at once', () {
    final errors = validator.validate(name: '', phone: '123', pickup: null, drop: null, pickupAt: null);
    expect(errors.keys, containsAll(BookingField.values));

    final ok = validator.validate(
      name: 'Priya',
      phone: '9876543210',
      pickup: station,
      drop: airport,
      pickupAt: now.add(const Duration(hours: 1)),
    );
    expect(ok, isEmpty);
  });
}
