import 'dart:async';

import 'package:bloc_test/bloc_test.dart';
import 'package:driver_booking/core/domain/trip_status.dart';
import 'package:driver_booking/core/error/failure.dart';
import 'package:driver_booking/core/result.dart';
import 'package:driver_booking/features/driver_trips/domain/driver_trip.dart';
import 'package:driver_booking/features/driver_trips/domain/status_change.dart';
import 'package:driver_booking/features/driver_trips/domain/trips_repository.dart';
import 'package:driver_booking/features/driver_trips/presentation/bloc/driver_trips_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import '../../trip_fixture.dart';

class MockTripsRepository extends Mock implements TripsRepository {}

void main() {
  const driverId = 'drv_1';
  late MockTripsRepository repository;
  late StreamController<Result<List<DriverTrip>>> updates;

  setUpAll(() => registerFallbackValue(TripStatus.onTheWay));

  setUp(() {
    repository = MockTripsRepository();
    updates = StreamController<Result<List<DriverTrip>>>();
    when(() => repository.watchMyTrips(driverId)).thenAnswer((_) => updates.stream);
  });

  tearDown(() {
    updates.close();
  });

  // Starts watching and feeds one snapshot, so tests can begin from a loaded list.
  Future<void> loaded(DriverTripsBloc bloc, List<DriverTrip> trips) async {
    bloc.add(const DriverTripsWatchStarted(driverId));
    await Future<void>.delayed(Duration.zero);
    updates.add(Ok(trips));
    await Future<void>.delayed(Duration.zero);
  }

  blocTest<DriverTripsBloc, DriverTripsState>(
    'loads trips from the stream and picks out the active one',
    build: () => DriverTripsBloc(repository),
    act: (bloc) => loaded(bloc, [trip('a', TripStatus.completed), trip('b', TripStatus.onTheWay)]),
    expect: () => [
      const DriverTripsState(view: DriverTripsView.loading, driverId: driverId),
      DriverTripsState(
        view: DriverTripsView.ready,
        driverId: driverId,
        trips: [trip('a', TripStatus.completed), trip('b', TripStatus.onTheWay)],
      ),
    ],
    verify: (bloc) => expect(bloc.state.activeTrip?.id, 'b'),
  );

  blocTest<DriverTripsBloc, DriverTripsState>(
    'the button sends only the next status and shows it right away',
    build: () => DriverTripsBloc(repository),
    setUp: () => when(() => repository.updateStatus('a', TripStatus.onTheWay))
        .thenAnswer((_) async => const Ok(StatusChange(bookingId: 'a', status: TripStatus.onTheWay, changed: true))),
    act: (bloc) async {
      await loaded(bloc, [trip('a', TripStatus.driverAssigned)]);
      bloc.add(const DriverTripAdvanced('a'));
    },
    skip: 2,
    expect: () => [
      DriverTripsState(
        view: DriverTripsView.ready,
        driverId: driverId,
        trips: [trip('a', TripStatus.driverAssigned)],
        updatingTripId: 'a',
      ),
      DriverTripsState(
        view: DriverTripsView.ready,
        driverId: driverId,
        trips: [trip('a', TripStatus.onTheWay)],
        lastChange: const StatusChange(bookingId: 'a', status: TripStatus.onTheWay, changed: true),
      ),
    ],
    verify: (_) => verify(() => repository.updateStatus('a', TripStatus.onTheWay)).called(1),
  );

  blocTest<DriverTripsBloc, DriverTripsState>(
    'a rejected status change keeps the old status and reports the error',
    build: () => DriverTripsBloc(repository),
    setUp: () =>
        when(() => repository.updateStatus('a', TripStatus.completed))
            .thenAnswer((_) async => const Err(ConflictFailure('Not allowed'))),
    act: (bloc) async {
      await loaded(bloc, [trip('a', TripStatus.tripStarted)]);
      bloc.add(const DriverTripAdvanced('a'));
    },
    skip: 3,
    expect: () => [
      DriverTripsState(
        view: DriverTripsView.ready,
        driverId: driverId,
        trips: [trip('a', TripStatus.tripStarted)],
        actionError: 'Not allowed',
      ),
    ],
  );

  blocTest<DriverTripsBloc, DriverTripsState>(
    "can't start a second trip while one is active",
    build: () => DriverTripsBloc(repository),
    act: (bloc) async {
      await loaded(bloc, [trip('a', TripStatus.arrivedAtPickup), trip('b', TripStatus.driverAssigned)]);
      bloc.add(const DriverTripAdvanced('b'));
    },
    skip: 2,
    expect: () => [
      isA<DriverTripsState>().having((s) => s.actionError, 'actionError', 'Finish DRV-a before starting another trip.'),
    ],
    verify: (_) => verifyNever(() => repository.updateStatus(any(), any())),
  );

  blocTest<DriverTripsBloc, DriverTripsState>(
    'completed trips have no next step',
    build: () => DriverTripsBloc(repository),
    act: (bloc) async {
      await loaded(bloc, [trip('a', TripStatus.completed)]);
      bloc.add(const DriverTripAdvanced('a'));
    },
    skip: 2,
    expect: () => <DriverTripsState>[],
    verify: (_) => verifyNever(() => repository.updateStatus(any(), any())),
  );

  blocTest<DriverTripsBloc, DriverTripsState>(
    'says the server is unreachable when the first snapshot never comes, then recovers',
    build: () => DriverTripsBloc(repository, firstLoadTimeout: const Duration(milliseconds: 20)),
    act: (bloc) async {
      bloc.add(const DriverTripsWatchStarted(driverId));
      await Future<void>.delayed(const Duration(milliseconds: 50));
      updates.add(Ok([trip('a', TripStatus.driverAssigned)]));
    },
    expect: () => [
      const DriverTripsState(view: DriverTripsView.loading, driverId: driverId),
      DriverTripsState(view: DriverTripsView.failure, driverId: driverId, message: const NetworkFailure().message),
      DriverTripsState(view: DriverTripsView.ready, driverId: driverId, trips: [trip('a', TripStatus.driverAssigned)]),
    ],
  );
}
