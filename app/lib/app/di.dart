import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:get_it/get_it.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/constants.dart';
import '../features/booking/data/firebase_booking_repository.dart';
import '../features/booking/data/geolocator_device_location.dart';
import '../features/booking/domain/booking_repository.dart';
import '../features/booking/domain/booking_validator.dart';
import '../features/booking/domain/device_location.dart';
import '../features/booking/presentation/bloc/booking_bloc.dart';
import '../features/booking/presentation/bloc/map_picker_bloc.dart';
import '../features/driver_auth/data/firebase_driver_auth_repository.dart';
import '../features/driver_auth/domain/driver_auth_repository.dart';
import '../features/driver_auth/presentation/bloc/driver_auth_bloc.dart';
import '../features/driver_trips/data/firebase_trips_repository.dart';
import '../features/driver_trips/domain/trips_repository.dart';
import '../features/driver_trips/presentation/bloc/driver_trips_bloc.dart';
import '../features/location_sharing/data/firebase_location_repository.dart';
import '../features/location_sharing/data/geolocator_location_source.dart';
import '../features/location_sharing/domain/location_repository.dart';
import '../features/location_sharing/domain/location_source.dart';
import '../features/location_sharing/presentation/bloc/location_sharing_bloc.dart';
import '../features/tracking/data/firebase_tracking_repository.dart';
import '../features/tracking/domain/tracking_repository.dart';
import '../features/tracking/presentation/bloc/tracking_bloc.dart';

final sl = GetIt.instance;

void setupDependencies() {
  sl
    ..registerLazySingleton<FirebaseFunctions>(() => FirebaseFunctions.instanceFor(region: functionsRegion))
    ..registerLazySingleton<FirebaseFirestore>(() => FirebaseFirestore.instance)
    ..registerLazySingleton<FirebaseAuth>(() => FirebaseAuth.instance)
    ..registerLazySingleton<SharedPreferencesAsync>(SharedPreferencesAsync.new)
    ..registerLazySingleton<BookingRepository>(() => FirebaseBookingRepository(sl()))
    ..registerLazySingleton<DeviceLocation>(GeolocatorDeviceLocation.new)
    ..registerLazySingleton<TrackingRepository>(() => FirebaseTrackingRepository(sl(), sl()))
    ..registerLazySingleton<DriverAuthRepository>(() => FirebaseDriverAuthRepository(sl(), sl(), sl()))
    ..registerLazySingleton<TripsRepository>(() => FirebaseTripsRepository(sl(), sl()))
    ..registerLazySingleton<LocationSource>(GeolocatorLocationSource.new)
    ..registerLazySingleton<LocationRepository>(() => FirebaseLocationRepository(sl()))
    ..registerFactory<BookingValidator>(BookingValidator.new)
    ..registerFactory<BookingBloc>(() => BookingBloc(sl(), sl()))
    ..registerFactory<MapPickerBloc>(() => MapPickerBloc(sl()))
    ..registerFactory<TrackingBloc>(() => TrackingBloc(sl()))
    // The driver blocs live for the whole app, not per screen, so location
    // sharing keeps going when the driver pops back to the start screen.
    ..registerLazySingleton<DriverAuthBloc>(() => DriverAuthBloc(sl()))
    ..registerLazySingleton<DriverTripsBloc>(() => DriverTripsBloc(sl()))
    ..registerLazySingleton<LocationSharingBloc>(() => LocationSharingBloc(sl(), sl()));
}
