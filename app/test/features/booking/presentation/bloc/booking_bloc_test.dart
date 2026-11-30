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
  var idSeq = 0;

  setUpAll(() {
    registerFallbackValue(
      BookingRequest(guestName: 'x', guestPhone: 'x', pickup: pickup, drop: drop, pickupAt: pickupAt, requestId: 'x'),
    );
  });

  setUp(() {
    repository = MockBookingRepository();
    idSeq = 0;
  });

  BookingBloc build() =>
      BookingBloc(repository, BookingValidator(clock: () => now), newRequestId: () => 'req_${++idSeq}');

  List<String> sentRequestIds() =>
      verify(() => repository.create(captureAny())).captured.cast<BookingRequest>().map((r) => r.requestId).toList();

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

  blocTest<BookingBloc, BookingState>(
    'Book again after a timeout sends the same request id',
    build: build,
    setUp: () {
      var calls = 0;
      when(() => repository.create(any()))
          .thenAnswer((_) async => ++calls == 1 ? const Err(NetworkFailure()) : const Ok(confirmation));
    },
    act: (bloc) async {
      fillValidForm(bloc);
      bloc.add(const BookingSubmitted());
      await Future<void>.delayed(Duration.zero);
      bloc.add(const BookingSubmitted());
    },
    verify: (bloc) {
      expect(sentRequestIds(), ['req_1', 'req_1']);
      expect(bloc.state.submitStatus, SubmitStatus.success);
    },
  );

  blocTest<BookingBloc, BookingState>(
    'changing the form after a failure starts a new request id',
    build: build,
    setUp: () => when(() => repository.create(any())).thenAnswer((_) async => const Err(NetworkFailure())),
    act: (bloc) async {
      fillValidForm(bloc);
      bloc.add(const BookingSubmitted());
      await Future<void>.delayed(Duration.zero);
      bloc
        ..add(const BookingNameChanged('Priya Shah'))
        ..add(const BookingSubmitted());
    },
    verify: (_) => expect(sentRequestIds(), ['req_1', 'req_2']),
  );

  blocTest<BookingBloc, BookingState>(
    'a second tap while the call is in flight is ignored',
    build: build,
    setUp: () => when(() => repository.create(any())).thenAnswer((_) async {
      await Future<void>.delayed(const Duration(milliseconds: 50));
      return const Ok(confirmation);
    }),
    act: (bloc) async {
      fillValidForm(bloc);
      bloc
        ..add(const BookingSubmitted())
        ..add(const BookingSubmitted());
    },
    wait: const Duration(milliseconds: 100),
    verify: (_) => verify(() => repository.create(any())).called(1),
  );

  test('the default request id is something the server accepts', () {
    final ids = List.generate(50, (_) => BookingBloc.randomRequestId());
    for (final id in ids) {
      expect(id, matches(RegExp(r'^[A-Za-z0-9_-]{16,64}$')));
    }
    expect(ids.toSet(), hasLength(50));
  });
}
