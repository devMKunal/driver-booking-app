import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:get_it/get_it.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/constants.dart';
import '../features/booking/data/firebase_booking_repository.dart';
import '../features/booking/domain/booking_repository.dart';
import '../features/booking/domain/booking_validator.dart';
import '../features/booking/presentation/bloc/booking_bloc.dart';
import '../features/tracking/data/firebase_tracking_repository.dart';
import '../features/tracking/domain/tracking_repository.dart';
import '../features/tracking/presentation/bloc/tracking_bloc.dart';

final sl = GetIt.instance;

void setupDependencies() {
  sl
    ..registerLazySingleton<FirebaseFunctions>(() => FirebaseFunctions.instanceFor(region: functionsRegion))
    ..registerLazySingleton<FirebaseFirestore>(() => FirebaseFirestore.instance)
    ..registerLazySingleton<SharedPreferencesAsync>(SharedPreferencesAsync.new)
    ..registerLazySingleton<BookingRepository>(() => FirebaseBookingRepository(sl()))
    ..registerLazySingleton<TrackingRepository>(() => FirebaseTrackingRepository(sl(), sl()))
    ..registerFactory<BookingValidator>(BookingValidator.new)
    ..registerFactory<BookingBloc>(() => BookingBloc(sl(), sl()))
    ..registerFactory<TrackingBloc>(() => TrackingBloc(sl()));
}
