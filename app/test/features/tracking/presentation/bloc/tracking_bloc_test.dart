import 'dart:async';

import 'package:bloc_test/bloc_test.dart';
import 'package:driver_booking/core/domain/place.dart';
import 'package:driver_booking/core/domain/trip_status.dart';
import 'package:driver_booking/core/error/failure.dart';
import 'package:driver_booking/core/result.dart';
import 'package:driver_booking/features/tracking/domain/assigned_driver.dart';
import 'package:driver_booking/features/tracking/domain/tracked_trip.dart';
import 'package:driver_booking/features/tracking/domain/tracking_repository.dart';
import 'package:driver_booking/features/tracking/presentation/bloc/tracking_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

class MockTrackingRepository extends Mock implements TrackingRepository {}

void main() {
  const token = 'tok_abcdefghijklmnopqrstuvwxyz123';
  final waiting = TrackedTrip(
    reference: 'DRV-4821',
    trackingToken: token,
    status: TripStatus.requested,
    pickup: const Place(lat: 18.5289, lng: 73.8744, label: 'Pune Station'),
    drop: const Place(lat: 18.5793, lng: 73.9089, label: 'Pune Airport'),
    pickupAt: DateTime(2026, 12, 1, 11),
  );
  final assigned = TrackedTrip(
    reference: waiting.reference,
    trackingToken: token,
    status: TripStatus.driverAssigned,
    pickup: waiting.pickup,
    drop: waiting.drop,
    pickupAt: waiting.pickupAt,
    driver: const AssignedDriver(name: 'Ramesh', phone: '+919999900001', vehicleNumber: 'MH12 AB 1234'),
  );

  late MockTrackingRepository repository;
  late StreamController<Result<TrackedTrip>> updates;

  setUp(() {
    repository = MockTrackingRepository();
    updates = StreamController<Result<TrackedTrip>>();
    when(() => repository.watch(token)).thenAnswer((_) => updates.stream);
    when(() => repository.saveLastToken(any())).thenAnswer((_) async {});
  });

  // Not awaited: close() on a stream nobody listened to never completes.
  tearDown(() {
    updates.close();
  });

  blocTest<TrackingBloc, TrackingState>(
    'waiting turns into an assigned driver when the doc changes',
    build: () => TrackingBloc(repository),
    act: (bloc) async {
      bloc.add(const TrackingStarted(token));
      await Future<void>.delayed(Duration.zero);
      updates.add(Ok(waiting));
      await Future<void>.delayed(Duration.zero);
      updates.add(Ok(assigned));
    },
    expect: () => [
      const TrackingState(trackingToken: token),
      TrackingState(view: TrackingView.ready, trackingToken: token, trip: waiting),
      TrackingState(view: TrackingView.ready, trackingToken: token, trip: assigned),
    ],
    verify: (_) => verify(() => repository.saveLastToken(token)).called(1),
  );

  blocTest<TrackingBloc, TrackingState>(
    'a stream error keeps the last trip on screen',
    build: () => TrackingBloc(repository),
    act: (bloc) async {
      bloc.add(const TrackingStarted(token));
      await Future<void>.delayed(Duration.zero);
      updates.add(Ok(waiting));
      await Future<void>.delayed(Duration.zero);
      updates.add(const Err(NetworkFailure()));
    },
    skip: 2,
    expect: () => [
      TrackingState(
        view: TrackingView.failure,
        trackingToken: token,
        trip: waiting,
        message: const NetworkFailure().message,
      ),
    ],
  );

  blocTest<TrackingBloc, TrackingState>(
    'last booking with nothing saved shows the empty state',
    build: () => TrackingBloc(repository),
    setUp: () => when(() => repository.lastToken()).thenAnswer((_) async => null),
    act: (bloc) => bloc.add(const TrackingLastBookingRequested()),
    expect: () => [const TrackingState(view: TrackingView.noSavedBooking)],
  );

  blocTest<TrackingBloc, TrackingState>(
    'last booking with a saved token starts watching it',
    build: () => TrackingBloc(repository),
    setUp: () => when(() => repository.lastToken()).thenAnswer((_) async => token),
    act: (bloc) async {
      bloc.add(const TrackingLastBookingRequested());
      await Future<void>.delayed(Duration.zero);
      updates.add(Ok(waiting));
    },
    expect: () => [
      const TrackingState(trackingToken: token),
      TrackingState(view: TrackingView.ready, trackingToken: token, trip: waiting),
    ],
  );
}
