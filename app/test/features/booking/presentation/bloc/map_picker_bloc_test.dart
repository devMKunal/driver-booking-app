import 'dart:async';

import 'package:bloc_test/bloc_test.dart';
import 'package:driver_booking/features/booking/domain/device_location.dart';
import 'package:driver_booking/features/booking/presentation/bloc/map_picker_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';
import 'package:mocktail/mocktail.dart';

class MockDeviceLocation extends Mock implements DeviceLocation {}

void main() {
  const here = LatLng(12.9716, 77.5946);
  const picked = LatLng(12.98, 77.6);
  late MockDeviceLocation location;

  setUp(() => location = MockDeviceLocation());

  blocTest<MapPickerBloc, MapPickerState>(
    'moves the map to the phone on open, without placing a pin',
    setUp: () => when(() => location.current()).thenAnswer((_) async => here),
    build: () => MapPickerBloc(location),
    act: (bloc) => bloc.add(const MapPickerStarted()),
    expect: () => [
      const MapPickerState(myLocationStatus: MyLocationStatus.locating),
      const MapPickerState(myLocation: here, myLocationStatus: MyLocationStatus.found, camera: here, cameraMoves: 1),
    ],
  );

  blocTest<MapPickerBloc, MapPickerState>(
    "doesn't move the map when it opened on the other end of the trip",
    setUp: () => when(() => location.current()).thenAnswer((_) async => here),
    build: () => MapPickerBloc(location),
    act: (bloc) => bloc.add(const MapPickerStarted(hasOther: true)),
    skip: 1,
    expect: () => [const MapPickerState(myLocation: here, myLocationStatus: MyLocationStatus.found)],
  );

  blocTest<MapPickerBloc, MapPickerState>(
    "doesn't move the map when the guest tapped before the location came back",
    setUp: () {
      final answer = Completer<LatLng?>();
      when(() => location.current()).thenAnswer((_) => answer.future);
      Future<void>.delayed(const Duration(milliseconds: 10), () => answer.complete(here));
    },
    build: () => MapPickerBloc(location),
    act: (bloc) async {
      bloc.add(const MapPickerStarted());
      await Future<void>.delayed(Duration.zero);
      bloc.add(const MapPickerTapped(picked));
    },
    wait: const Duration(milliseconds: 30),
    verify: (bloc) {
      expect(bloc.state.point, picked);
      expect(bloc.state.myLocation, here);
      expect(bloc.state.cameraMoves, 0);
    },
  );

  blocTest<MapPickerBloc, MapPickerState>(
    'stays quiet when location is unavailable on open',
    setUp: () => when(() => location.current()).thenAnswer((_) async => null),
    build: () => MapPickerBloc(location),
    act: (bloc) => bloc.add(const MapPickerStarted()),
    skip: 1,
    expect: () => [const MapPickerState(myLocationStatus: MyLocationStatus.unavailable)],
  );

  blocTest<MapPickerBloc, MapPickerState>(
    'the button pins the current location and moves the map there',
    setUp: () => when(() => location.current()).thenAnswer((_) async => here),
    build: () => MapPickerBloc(location),
    seed: () => const MapPickerState(myLocationStatus: MyLocationStatus.unavailable),
    act: (bloc) => bloc.add(const MapPickerMyLocationPressed()),
    expect: () => [
      const MapPickerState(myLocationStatus: MyLocationStatus.locating),
      const MapPickerState(
        point: here,
        myLocation: here,
        myLocationStatus: MyLocationStatus.found,
        camera: here,
        cameraMoves: 1,
      ),
    ],
  );

  blocTest<MapPickerBloc, MapPickerState>(
    'the button says so when there is no location',
    setUp: () => when(() => location.current()).thenAnswer((_) async => null),
    build: () => MapPickerBloc(location),
    seed: () => const MapPickerState(myLocationStatus: MyLocationStatus.unavailable),
    act: (bloc) => bloc.add(const MapPickerMyLocationPressed()),
    skip: 1,
    expect: () => [const MapPickerState(myLocationStatus: MyLocationStatus.unavailable, buttonFailures: 1)],
  );

  blocTest<MapPickerBloc, MapPickerState>(
    'a press while the first lookup runs pins its answer instead of asking twice',
    setUp: () {
      final answer = Completer<LatLng?>();
      when(() => location.current()).thenAnswer((_) => answer.future);
      Future<void>.delayed(const Duration(milliseconds: 10), () => answer.complete(here));
    },
    build: () => MapPickerBloc(location),
    act: (bloc) async {
      bloc.add(const MapPickerStarted());
      await Future<void>.delayed(Duration.zero);
      bloc.add(const MapPickerMyLocationPressed());
    },
    wait: const Duration(milliseconds: 30),
    verify: (bloc) {
      verify(() => location.current()).called(1);
      expect(bloc.state.point, here);
      expect(bloc.state.cameraMoves, 1);
    },
  );
}
