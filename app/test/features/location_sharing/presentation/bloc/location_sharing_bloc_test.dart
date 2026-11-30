import 'dart:async';

import 'package:bloc_test/bloc_test.dart';
import 'package:driver_booking/core/error/failure.dart';
import 'package:driver_booking/core/result.dart';
import 'package:driver_booking/features/location_sharing/domain/driver_position.dart';
import 'package:driver_booking/features/location_sharing/domain/location_repository.dart';
import 'package:driver_booking/features/location_sharing/domain/location_source.dart';
import 'package:driver_booking/features/location_sharing/presentation/bloc/location_sharing_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

class MockLocationSource extends Mock implements LocationSource {}

class MockLocationRepository extends Mock implements LocationRepository {}

void main() {
  const bookingId = 'b1';
  const here = DriverPosition(lat: 18.52, lng: 73.85, accuracy: 5);
  const there = DriverPosition(lat: 18.53, lng: 73.86, accuracy: 5);
  final sentAt = DateTime(2026, 12, 1, 10);

  late MockLocationSource source;
  late MockLocationRepository repository;
  late StreamController<DriverPosition> positions;

  setUpAll(() => registerFallbackValue(here));

  setUp(() {
    source = MockLocationSource();
    repository = MockLocationRepository();
    positions = StreamController<DriverPosition>.broadcast();
    when(() => source.requestAccess()).thenAnswer((_) async => LocationAccess.granted);
    when(() => source.checkAccess()).thenAnswer((_) async => LocationAccess.granted);
    when(() => source.positions()).thenAnswer((_) => positions.stream);
    when(() => repository.push(any(), any())).thenAnswer((_) async => const Ok(null));
  });

  tearDown(() {
    positions.close();
  });

  LocationSharingBloc build() =>
      LocationSharingBloc(source, repository, pushInterval: const Duration(milliseconds: 30), clock: () => sentAt);

  blocTest<LocationSharingBloc, LocationSharingState>(
    'an active trip starts sharing and sends the first fix right away',
    build: build,
    act: (bloc) async {
      bloc.add(const LocationSharingTripChanged(bookingId));
      await Future<void>.delayed(Duration.zero);
      positions.add(here);
    },
    wait: const Duration(milliseconds: 10),
    expect: () => [
      const LocationSharingState(status: LocationSharingStatus.starting, bookingId: bookingId),
      const LocationSharingState(status: LocationSharingStatus.sharing, bookingId: bookingId),
      LocationSharingState(status: LocationSharingStatus.sharing, bookingId: bookingId, lastSentAt: sentAt),
    ],
    verify: (_) => verify(() => repository.push(bookingId, here)).called(1),
  );

  blocTest<LocationSharingBloc, LocationSharingState>(
    'does not resend the same fix on later ticks',
    build: build,
    act: (bloc) async {
      bloc.add(const LocationSharingTripChanged(bookingId));
      await Future<void>.delayed(Duration.zero);
      positions.add(here);
    },
    wait: const Duration(milliseconds: 100),
    verify: (_) => verify(() => repository.push(bookingId, any())).called(1),
  );

  blocTest<LocationSharingBloc, LocationSharingState>(
    'sends each new fix on the next tick',
    build: build,
    act: (bloc) async {
      bloc.add(const LocationSharingTripChanged(bookingId));
      await Future<void>.delayed(Duration.zero);
      positions.add(here);
      await Future<void>.delayed(const Duration(milliseconds: 10));
      positions.add(there);
    },
    wait: const Duration(milliseconds: 100),
    verify: (_) {
      verify(() => repository.push(bookingId, here)).called(1);
      verify(() => repository.push(bookingId, there)).called(1);
    },
  );

  blocTest<LocationSharingBloc, LocationSharingState>(
    'ignores the same fix delivered twice by the GPS stream',
    build: build,
    act: (bloc) async {
      final fixedAt = DateTime(2026, 12, 1, 9, 59, 50);
      bloc.add(const LocationSharingTripChanged(bookingId));
      await Future<void>.delayed(Duration.zero);
      positions.add(DriverPosition(lat: 18.52, lng: 73.85, fixedAt: fixedAt));
      await Future<void>.delayed(const Duration(milliseconds: 10));
      positions.add(DriverPosition(lat: 18.52, lng: 73.85, fixedAt: fixedAt));
    },
    wait: const Duration(milliseconds: 100),
    verify: (_) => verify(() => repository.push(bookingId, any())).called(1),
  );

  blocTest<LocationSharingBloc, LocationSharingState>(
    'a failed push is tried again on the next tick',
    build: build,
    setUp: () {
      var calls = 0;
      when(() => repository.push(any(), any()))
          .thenAnswer((_) async => calls++ == 0 ? const Err(NetworkFailure('offline')) : const Ok(null));
    },
    act: (bloc) async {
      bloc.add(const LocationSharingTripChanged(bookingId));
      await Future<void>.delayed(Duration.zero);
      positions.add(here);
    },
    wait: const Duration(milliseconds: 100),
    verify: (bloc) {
      verify(() => repository.push(bookingId, here)).called(2);
      expect(bloc.state.pushError, isNull);
    },
  );

  blocTest<LocationSharingBloc, LocationSharingState>(
    'permission denied shows the problem and never listens to GPS',
    build: build,
    setUp: () => when(() => source.requestAccess()).thenAnswer((_) async => LocationAccess.deniedForever),
    act: (bloc) => bloc.add(const LocationSharingTripChanged(bookingId)),
    expect: () => [
      const LocationSharingState(status: LocationSharingStatus.starting, bookingId: bookingId),
      const LocationSharingState(status: LocationSharingStatus.permissionDeniedForever, bookingId: bookingId),
    ],
    verify: (_) => verifyNever(() => source.positions()),
  );

  blocTest<LocationSharingBloc, LocationSharingState>(
    'the open settings button goes to app settings when Android stopped asking',
    build: build,
    setUp: () => when(() => source.openAppSettings()).thenAnswer((_) async => true),
    seed: () => const LocationSharingState(status: LocationSharingStatus.permissionDeniedForever, bookingId: bookingId),
    act: (bloc) => bloc.add(const LocationSharingFixRequested()),
    verify: (_) => verify(() => source.openAppSettings()).called(1),
  );

  blocTest<LocationSharingBloc, LocationSharingState>(
    'stops when the backend says the trip is no longer active',
    build: build,
    setUp: () =>
        when(() => repository.push(any(), any()))
            .thenAnswer((_) async => const Err(ConflictFailure('Trip is not active'))),
    act: (bloc) async {
      bloc.add(const LocationSharingTripChanged(bookingId));
      await Future<void>.delayed(Duration.zero);
      positions.add(here);
    },
    wait: const Duration(milliseconds: 80),
    skip: 2,
    expect: () => [const LocationSharingState()],
    verify: (_) {
      verify(() => repository.push(bookingId, here)).called(1);
      expect(positions.hasListener, isFalse);
    },
  );

  blocTest<LocationSharingBloc, LocationSharingState>(
    'a network error keeps sharing and shows it',
    build: build,
    setUp: () =>
        when(() => repository.push(any(), any())).thenAnswer((_) async => const Err(NetworkFailure('offline'))),
    act: (bloc) async {
      bloc.add(const LocationSharingTripChanged(bookingId));
      await Future<void>.delayed(Duration.zero);
      positions.add(here);
    },
    wait: const Duration(milliseconds: 10),
    skip: 2,
    expect: () => [
      const LocationSharingState(status: LocationSharingStatus.sharing, bookingId: bookingId, pushError: 'offline'),
    ],
  );

  blocTest<LocationSharingBloc, LocationSharingState>(
    'completing the trip (no active trip) stops GPS',
    build: build,
    act: (bloc) async {
      bloc.add(const LocationSharingTripChanged(bookingId));
      await Future<void>.delayed(Duration.zero);
      bloc.add(const LocationSharingTripChanged(null));
    },
    skip: 2,
    expect: () => [const LocationSharingState()],
    verify: (_) => expect(positions.hasListener, isFalse),
  );

  blocTest<LocationSharingBloc, LocationSharingState>(
    'GPS turned off mid-trip shows the problem, and coming back retries',
    build: build,
    act: (bloc) async {
      bloc.add(const LocationSharingTripChanged(bookingId));
      await Future<void>.delayed(Duration.zero);
      positions.addError(const LocationAccessLost(LocationAccess.serviceDisabled));
      await Future<void>.delayed(Duration.zero);
      bloc.add(const LocationSharingRetried());
    },
    skip: 2,
    expect: () => [
      const LocationSharingState(status: LocationSharingStatus.serviceDisabled, bookingId: bookingId),
      const LocationSharingState(status: LocationSharingStatus.starting, bookingId: bookingId),
      const LocationSharingState(status: LocationSharingStatus.sharing, bookingId: bookingId),
    ],
  );

  blocTest<LocationSharingBloc, LocationSharingState>(
    'after a denial, coming back to the app does not ask again',
    build: build,
    setUp: () {
      when(() => source.requestAccess()).thenAnswer((_) async => LocationAccess.denied);
      when(() => source.checkAccess()).thenAnswer((_) async => LocationAccess.denied);
    },
    act: (bloc) async {
      bloc.add(const LocationSharingTripChanged(bookingId));
      await Future<void>.delayed(Duration.zero);
      bloc
        ..add(const LocationSharingRetried())
        ..add(const LocationSharingRetried())
        ..add(const LocationSharingRetried());
    },
    expect: () => [
      const LocationSharingState(status: LocationSharingStatus.starting, bookingId: bookingId),
      const LocationSharingState(status: LocationSharingStatus.permissionDenied, bookingId: bookingId),
    ],
    verify: (_) => verify(() => source.requestAccess()).called(1),
  );

  blocTest<LocationSharingBloc, LocationSharingState>(
    'after a denial, allowing it in settings starts sharing on resume',
    build: build,
    setUp: () => when(() => source.requestAccess()).thenAnswer((_) async => LocationAccess.deniedForever),
    act: (bloc) async {
      bloc.add(const LocationSharingTripChanged(bookingId));
      await Future<void>.delayed(Duration.zero);
      // Driver allowed it in settings, so the next ask returns granted without a dialog.
      when(() => source.requestAccess()).thenAnswer((_) async => LocationAccess.granted);
      bloc.add(const LocationSharingRetried());
    },
    skip: 2,
    expect: () => [
      const LocationSharingState(status: LocationSharingStatus.starting, bookingId: bookingId),
      const LocationSharingState(status: LocationSharingStatus.sharing, bookingId: bookingId),
    ],
  );

  blocTest<LocationSharingBloc, LocationSharingState>(
    'the banner button asks again after a plain denial',
    build: build,
    setUp: () => when(() => source.requestAccess()).thenAnswer((_) async => LocationAccess.denied),
    act: (bloc) async {
      bloc.add(const LocationSharingTripChanged(bookingId));
      await Future<void>.delayed(Duration.zero);
      bloc.add(const LocationSharingFixRequested());
    },
    verify: (_) => verify(() => source.requestAccess()).called(2),
  );

  blocTest<LocationSharingBloc, LocationSharingState>(
    'coming back from settings asks once, which covers "Ask every time"',
    build: build,
    setUp: () {
      when(() => source.openAppSettings()).thenAnswer((_) async => true);
      // "Ask every time" still reads as denied without a request.
      when(() => source.checkAccess()).thenAnswer((_) async => LocationAccess.denied);
    },
    seed: () => const LocationSharingState(status: LocationSharingStatus.permissionDeniedForever, bookingId: bookingId),
    act: (bloc) async {
      bloc.add(const LocationSharingFixRequested());
      await Future<void>.delayed(Duration.zero);
      bloc.add(const LocationSharingRetried());
      await Future<void>.delayed(Duration.zero);
      // The dialog's own pause/resume must not ask a second time.
      bloc.add(const LocationSharingRetried());
    },
    expect: () => [
      const LocationSharingState(status: LocationSharingStatus.starting, bookingId: bookingId),
      const LocationSharingState(status: LocationSharingStatus.sharing, bookingId: bookingId),
    ],
    verify: (_) => verify(() => source.requestAccess()).called(1),
  );

  blocTest<LocationSharingBloc, LocationSharingState>(
    'a resume without going to settings only checks',
    build: build,
    setUp: () => when(() => source.checkAccess()).thenAnswer((_) async => LocationAccess.denied),
    seed: () => const LocationSharingState(status: LocationSharingStatus.permissionDeniedForever, bookingId: bookingId),
    act: (bloc) => bloc.add(const LocationSharingRetried()),
    expect: () => <LocationSharingState>[],
    verify: (_) => verifyNever(() => source.requestAccess()),
  );

  blocTest<LocationSharingBloc, LocationSharingState>(
    'a permission request that throws shows the banner instead of hanging on "Starting GPS"',
    build: build,
    setUp: () => when(() => source.requestAccess()).thenThrow(Exception('request already running')),
    act: (bloc) => bloc.add(const LocationSharingTripChanged(bookingId)),
    expect: () => [
      const LocationSharingState(status: LocationSharingStatus.starting, bookingId: bookingId),
      const LocationSharingState(status: LocationSharingStatus.permissionDenied, bookingId: bookingId),
    ],
    errors: () => [isA<Exception>()],
  );
}
