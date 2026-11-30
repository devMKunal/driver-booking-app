import 'dart:async';

import 'package:bloc_test/bloc_test.dart';
import 'package:driver_booking/core/domain/trip_status.dart';
import 'package:driver_booking/core/error/failure.dart';
import 'package:driver_booking/core/result.dart';
import 'package:driver_booking/features/tracking/domain/tracked_trip.dart';
import 'package:driver_booking/features/tracking/domain/tracking_repository.dart';
import 'package:driver_booking/features/tracking/presentation/bloc/tracking_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import '../../tracking_fixture.dart';

class MockTrackingRepository extends Mock implements TrackingRepository {}

void main() {
  const token = fixtureToken;
  final start = DateTime.utc(2026, 12, 1, 5, 40);
  final waiting = fixtureTrip(TripStatus.requested);
  final assigned = fixtureTrip(TripStatus.driverAssigned);
  final onTheWay = fixtureTrip(TripStatus.onTheWay, location: fixtureLocation(start));
  final completed = fixtureTrip(TripStatus.completed, location: fixtureLocation(start));

  late MockTrackingRepository repository;
  late StreamController<Result<TrackedTrip>> updates;
  late StreamController<void> ticks;
  late DateTime now;

  TrackingBloc build() => TrackingBloc(repository, clock: () => now, ticker: () => ticks.stream);

  // Lets the bloc handle whatever was just added to a stream.
  Future<void> settle() => Future<void>.delayed(Duration.zero);

  setUp(() {
    now = start;
    repository = MockTrackingRepository();
    updates = StreamController<Result<TrackedTrip>>();
    ticks = StreamController<void>.broadcast();
    when(() => repository.watch(token)).thenAnswer((_) => updates.stream);
    when(() => repository.saveLastToken(any())).thenAnswer((_) async {});
  });

  // Not awaited: close() on a stream nobody listened to never completes.
  tearDown(() {
    updates.close();
    ticks.close();
  });

  blocTest<TrackingBloc, TrackingState>(
    'waiting turns into an assigned driver when the doc changes',
    build: build,
    act: (bloc) async {
      bloc.add(const TrackingStarted(token));
      await settle();
      updates.add(Ok(waiting));
      await settle();
      updates.add(Ok(assigned));
    },
    expect: () => [
      const TrackingState(trackingToken: token),
      TrackingState(view: TrackingView.ready, trackingToken: token, trip: waiting, now: start),
      TrackingState(view: TrackingView.ready, trackingToken: token, trip: assigned, now: start),
    ],
    verify: (_) => verify(() => repository.saveLastToken(token)).called(1),
  );

  blocTest<TrackingBloc, TrackingState>(
    'a stream error keeps the last trip on screen',
    build: build,
    act: (bloc) async {
      bloc.add(const TrackingStarted(token));
      await settle();
      updates.add(Ok(waiting));
      await settle();
      updates.add(const Err(NetworkFailure()));
    },
    skip: 2,
    expect: () => [
      TrackingState(
        view: TrackingView.failure,
        trackingToken: token,
        trip: waiting,
        message: const NetworkFailure().message,
        now: start,
      ),
    ],
  );

  blocTest<TrackingBloc, TrackingState>(
    'unknown token shows not found',
    build: build,
    act: (bloc) async {
      bloc.add(const TrackingStarted(token));
      await settle();
      updates.add(const Err(NotFoundFailure('No booking found for this token.')));
    },
    skip: 1,
    expect: () => [
      const TrackingState(
        view: TrackingView.notFound,
        trackingToken: token,
        message: 'No booking found for this token.',
      ),
    ],
  );

  blocTest<TrackingBloc, TrackingState>(
    'last booking with nothing saved shows the empty state',
    build: build,
    setUp: () => when(() => repository.lastToken()).thenAnswer((_) async => null),
    act: (bloc) => bloc.add(const TrackingLastBookingRequested()),
    expect: () => [const TrackingState(view: TrackingView.noSavedBooking)],
  );

  blocTest<TrackingBloc, TrackingState>(
    'last booking with a saved token starts watching it',
    build: build,
    setUp: () => when(() => repository.lastToken()).thenAnswer((_) async => token),
    act: (bloc) async {
      bloc.add(const TrackingLastBookingRequested());
      await settle();
      updates.add(Ok(waiting));
    },
    expect: () => [
      const TrackingState(trackingToken: token),
      TrackingState(view: TrackingView.ready, trackingToken: token, trip: waiting, now: start),
    ],
  );

  group('live location', () {
    blocTest<TrackingBloc, TrackingState>(
      'the clock does not tick before the driver starts',
      build: build,
      act: (bloc) async {
        bloc.add(const TrackingStarted(token));
        await settle();
        updates.add(Ok(assigned));
        await settle();
        now = start.add(const Duration(minutes: 5));
        ticks.add(null);
      },
      skip: 1,
      expect: () => [TrackingState(view: TrackingView.ready, trackingToken: token, trip: assigned, now: start)],
      verify: (bloc) => expect(bloc.state.locationAge, isNull),
    );

    blocTest<TrackingBloc, TrackingState>(
      'goes stale after 30 s with no new point',
      build: build,
      act: (bloc) async {
        bloc.add(const TrackingStarted(token));
        await settle();
        updates.add(Ok(onTheWay));
        await settle();
        now = start.add(const Duration(seconds: 12));
        ticks.add(null);
        await settle();
        now = start.add(const Duration(seconds: 31));
        ticks.add(null);
      },
      skip: 1,
      expect: () => [
        isA<TrackingState>()
            .having((s) => s.locationAge, 'age', Duration.zero)
            .having((s) => s.isLocationStale, 'stale', false),
        isA<TrackingState>()
            .having((s) => s.locationAge, 'age', const Duration(seconds: 12))
            .having((s) => s.isLocationStale, 'stale', false),
        isA<TrackingState>()
            .having((s) => s.locationAge, 'age', const Duration(seconds: 31))
            .having((s) => s.isLocationStale, 'stale', true),
      ],
    );

    blocTest<TrackingBloc, TrackingState>(
      'a new point clears the stale warning',
      build: build,
      act: (bloc) async {
        bloc.add(const TrackingStarted(token));
        await settle();
        updates.add(Ok(onTheWay));
        await settle();
        now = start.add(const Duration(seconds: 45));
        ticks.add(null);
        await settle();
        final fresh = fixtureTrip(TripStatus.onTheWay, location: fixtureLocation(now));
        updates.add(Ok(fresh));
      },
      skip: 2,
      expect: () => [
        isA<TrackingState>().having((s) => s.isLocationStale, 'stale', true),
        isA<TrackingState>()
            .having((s) => s.isLocationStale, 'stale', false)
            .having((s) => s.locationAge, 'age', Duration.zero),
      ],
    );

    blocTest<TrackingBloc, TrackingState>(
      'completion hides the marker and stops the clock',
      build: build,
      act: (bloc) async {
        bloc.add(const TrackingStarted(token));
        await settle();
        updates.add(Ok(onTheWay));
        await settle();
        updates.add(Ok(completed));
        await settle();
        now = start.add(const Duration(minutes: 2));
        ticks.add(null);
      },
      skip: 2,
      expect: () => [TrackingState(view: TrackingView.ready, trackingToken: token, trip: completed, now: start)],
      verify: (bloc) {
        expect(bloc.state.trip!.visibleDriverLocation, isNull);
        expect(bloc.state.isLocationStale, isFalse);
        expect(ticks.hasListener, isFalse);
      },
    );
  });

  blocTest<TrackingBloc, TrackingState>(
    'says the server is unreachable when nothing arrives, then recovers when the doc does',
    build: () => TrackingBloc(
      repository,
      clock: () => now,
      ticker: () => ticks.stream,
      firstLoadTimeout: const Duration(milliseconds: 20),
    ),
    act: (bloc) async {
      bloc.add(const TrackingStarted(token));
      await Future<void>.delayed(const Duration(milliseconds: 50));
      updates.add(Ok(completed));
    },
    expect: () => [
      const TrackingState(trackingToken: token),
      TrackingState(view: TrackingView.failure, trackingToken: token, message: const NetworkFailure().message),
      TrackingState(view: TrackingView.ready, trackingToken: token, trip: completed, now: start),
    ],
  );

  blocTest<TrackingBloc, TrackingState>(
    'no timeout error once the first doc is in',
    build: () => TrackingBloc(
      repository,
      clock: () => now,
      ticker: () => ticks.stream,
      firstLoadTimeout: const Duration(milliseconds: 20),
    ),
    act: (bloc) async {
      bloc.add(const TrackingStarted(token));
      await settle();
      updates.add(Ok(completed));
      await Future<void>.delayed(const Duration(milliseconds: 50));
    },
    expect: () => [
      const TrackingState(trackingToken: token),
      TrackingState(view: TrackingView.ready, trackingToken: token, trip: completed, now: start),
    ],
  );
}
