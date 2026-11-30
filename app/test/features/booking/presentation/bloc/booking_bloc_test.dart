import 'package:bloc_test/bloc_test.dart';
import 'package:driver_booking/core/domain/place.dart';
import 'package:driver_booking/core/domain/trip_status.dart';
import 'package:driver_booking/core/error/failure.dart';
import 'package:driver_booking/core/result.dart';
import 'package:driver_booking/features/booking/domain/booking_confirmation.dart';
import 'package:driver_booking/features/booking/domain/booking_repository.dart';
import 'package:driver_booking/features/booking/domain/booking_request.dart';
import 'package:driver_booking/features/booking/domain/booking_validator.dart';
import 'package:driver_booking/features/booking/presentation/bloc/booking_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

class MockBookingRepository extends Mock implements BookingRepository {}

void main() {
  final now = DateTime(2026, 12, 1, 10);
  final pickupAt = now.add(const Duration(hours: 1));
  const pickup = Place(lat: 18.5289, lng: 73.8744, label: 'Pune Station');
  const drop = Place(lat: 18.5793, lng: 73.9089, label: 'Pune Airport');
  const confirmation = BookingConfirmation(
    reference: 'DRV-4821',
    trackingToken: 'tok_abcdefghijklmnopqrstuvwxyz123',
    status: TripStatus.driverAssigned,
  );

  late MockBookingRepository repository;

  setUpAll(() {
    registerFallbackValue(
      BookingRequest(guestName: 'x', guestPhone: 'x', pickup: pickup, drop: drop, pickupAt: pickupAt),
    );
  });

  setUp(() => repository = MockBookingRepository());

  BookingBloc build() => BookingBloc(repository, BookingValidator(clock: () => now));

  void fillValidForm(BookingBloc bloc) {
    bloc
      ..add(const BookingNameChanged('Priya'))
      ..add(const BookingPhoneChanged('98765 43210'))
      ..add(const BookingPickupChanged(pickup))
      ..add(const BookingDropChanged(drop))
      ..add(BookingPickupAtChanged(pickupAt));
  }

  blocTest<BookingBloc, BookingState>(
    'submitting an empty form shows errors and never calls the backend',
    build: build,
    act: (bloc) => bloc.add(const BookingSubmitted()),
    verify: (bloc) {
      expect(bloc.state.showErrors, isTrue);
      expect(bloc.state.errorFor(BookingField.guestName), isNotNull);
      expect(bloc.state.errorFor(BookingField.pickupAt), isNotNull);
      verifyNever(() => repository.create(any()));
    },
  );

  blocTest<BookingBloc, BookingState>(
    'valid form sends a normalised phone and ends in success',
    build: build,
    setUp: () => when(() => repository.create(any())).thenAnswer((_) async => const Ok(confirmation)),
    act: (bloc) {
      fillValidForm(bloc);
      bloc.add(const BookingSubmitted());
    },
    skip: 5,
    expect: () => [
      isA<BookingState>().having((s) => s.submitStatus, 'status', SubmitStatus.submitting),
      isA<BookingState>()
          .having((s) => s.submitStatus, 'status', SubmitStatus.success)
          .having((s) => s.confirmation, 'confirmation', confirmation),
    ],
    verify: (_) {
      final sent = verify(() => repository.create(captureAny())).captured.single as BookingRequest;
      expect(sent.guestPhone, '+919876543210');
    },
  );

  blocTest<BookingBloc, BookingState>(
    'server field errors land on the right field',
    build: build,
    setUp: () =>
        when(() => repository.create(any()))
            .thenAnswer((_) async => const Err(ValidationFailure({'pickupAt': "Pickup time can't be in the past"}))),
    act: (bloc) {
      fillValidForm(bloc);
      bloc.add(const BookingSubmitted());
    },
    verify: (bloc) {
      expect(bloc.state.submitStatus, SubmitStatus.failure);
      expect(bloc.state.errorFor(BookingField.pickupAt), "Pickup time can't be in the past");
      expect(bloc.state.submitError, isNull);
    },
  );

  blocTest<BookingBloc, BookingState>(
    'network failure keeps the form and shows a message',
    build: build,
    setUp: () => when(() => repository.create(any())).thenAnswer((_) async => const Err(NetworkFailure())),
    act: (bloc) {
      fillValidForm(bloc);
      bloc.add(const BookingSubmitted());
    },
    verify: (bloc) {
      expect(bloc.state.submitStatus, SubmitStatus.failure);
      expect(bloc.state.submitError, const NetworkFailure().message);
      expect(bloc.state.name, 'Priya');
    },
  );
}
