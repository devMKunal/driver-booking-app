import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../features/driver_auth/presentation/bloc/driver_auth_bloc.dart';
import '../features/driver_trips/presentation/bloc/driver_trips_bloc.dart';
import '../features/location_sharing/presentation/bloc/location_sharing_bloc.dart';
import 'di.dart';
import 'driver_session.dart';
import 'router.dart';
import 'theme.dart';

class DriverBookingApp extends StatefulWidget {
  const DriverBookingApp({super.key, this.initialLocation = Routes.home});

  final String initialLocation;

  @override
  State<DriverBookingApp> createState() => _DriverBookingAppState();
}

class _DriverBookingAppState extends State<DriverBookingApp> {
  late final GoRouter _router = buildRouter(sl<DriverAuthBloc>(), initialLocation: widget.initialLocation);

  @override
  void dispose() {
    _router.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MultiBlocProvider(
      providers: [
        BlocProvider.value(value: sl<DriverAuthBloc>()),
        BlocProvider.value(value: sl<DriverTripsBloc>()),
        BlocProvider.value(value: sl<LocationSharingBloc>()),
      ],
      child: DriverSession(
        child: MaterialApp.router(
          title: 'Driver Booking',
          debugShowCheckedModeBanner: false,
          theme: buildTheme(),
          routerConfig: _router,
        ),
      ),
    );
  }
}
