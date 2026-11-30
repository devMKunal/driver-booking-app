import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../features/booking/presentation/bloc/booking_bloc.dart';
import '../features/booking/presentation/bloc/map_picker_bloc.dart';
import '../features/booking/presentation/screens/booking_form_screen.dart';
import '../features/booking/presentation/screens/map_picker_screen.dart';
import '../features/driver_auth/presentation/bloc/driver_auth_bloc.dart';
import '../features/driver_auth/presentation/screens/driver_sign_in_screen.dart';
import '../features/driver_trips/presentation/screens/driver_trips_screen.dart';
import '../features/driver_trips/presentation/screens/trip_detail_screen.dart';
import '../features/role_select/presentation/screens/role_select_screen.dart';
import '../features/tracking/presentation/bloc/tracking_bloc.dart';
import '../features/tracking/presentation/screens/track_token_screen.dart';
import '../features/tracking/presentation/screens/tracking_screen.dart';
import 'di.dart';

abstract final class Routes {
  static const home = '/';
  static const book = '/book';
  static const pickPlace = '/pick-place';
  static const trackEntry = '/track';
  static const trackLast = '/track/last';
  static String track(String token) => '/track/$token';

  static const driver = '/driver';
  static const driverSignIn = '/driver/sign-in';
  static const driverTrips = '/driver/trips';
  static String driverTrip(String id) => '/driver/trips/$id';
}

GoRouter buildRouter(DriverAuthBloc auth, {String initialLocation = Routes.home}) {
  return GoRouter(
    initialLocation: initialLocation,
    refreshListenable: _SignedInNotifier(auth),
    redirect: (context, state) {
      final path = state.uri.path;
      if (!path.startsWith(Routes.driver)) return null;
      final signedIn = auth.state.isSignedIn;
      if (!signedIn) return path == Routes.driverSignIn ? null : Routes.driverSignIn;
      if (path == Routes.driver || path == Routes.driverSignIn) return Routes.driverTrips;
      return null;
    },
    routes: [
      GoRoute(
        path: Routes.home,
        builder: (context, state) => const RoleSelectScreen(),
        routes: [
          GoRoute(
            path: 'book',
            builder: (context, state) =>
                BlocProvider(create: (_) => sl<BookingBloc>(), child: const BookingFormScreen()),
          ),
          GoRoute(
            path: 'track',
            builder: (context, state) => const TrackTokenScreen(),
            routes: [
              // Listed before ':token' so it wins. Real tokens are 32 chars,
              // so one can never be "last".
              GoRoute(
                path: 'last',
                builder: (context, state) => BlocProvider(
                  create: (_) => sl<TrackingBloc>()..add(const TrackingLastBookingRequested()),
                  child: const TrackingScreen(),
                ),
              ),
              GoRoute(
                path: ':token',
                builder: (context, state) => BlocProvider(
                  create: (_) => sl<TrackingBloc>()..add(TrackingStarted(state.pathParameters['token']!)),
                  child: const TrackingScreen(),
                ),
              ),
            ],
          ),
        ],
      ),
      // Only here so "/driver" matches. The redirect above picks sign-in or trips.
      GoRoute(path: Routes.driver, redirect: (context, state) => Routes.driverTrips),
      GoRoute(path: Routes.driverSignIn, builder: (context, state) => const DriverSignInScreen()),
      GoRoute(
        path: Routes.driverTrips,
        builder: (context, state) => const DriverTripsScreen(),
        routes: [
          GoRoute(
            path: ':id',
            builder: (context, state) => TripDetailScreen(tripId: state.pathParameters['id']!),
          ),
        ],
      ),
      // Top level on purpose: pushing it keeps the form screen (and its bloc)
      // underneath, so the picked place comes back to the same form.
      GoRoute(
        path: Routes.pickPlace,
        builder: (context, state) {
          final extra = state.extra;
          final args = extra is MapPickerArgs ? extra : const MapPickerArgs(kind: PlaceKind.pickup);
          return BlocProvider(
            create: (_) =>
                sl<MapPickerBloc>()..add(MapPickerStarted(initial: args.initial?.latLng, hasOther: args.other != null)),
            child: MapPickerScreen(args: args),
          );
        },
      ),
    ],
  );
}

/// Re-runs the redirect only when the driver signs in or out, not on every
/// auth state change (typing a code shouldn't rebuild routes).
class _SignedInNotifier extends ChangeNotifier {
  _SignedInNotifier(DriverAuthBloc auth) : _signedIn = auth.state.isSignedIn {
    _subscription = auth.stream.listen((state) {
      if (state.isSignedIn == _signedIn) return;
      _signedIn = state.isSignedIn;
      notifyListeners();
    });
  }

  bool _signedIn;
  late final StreamSubscription<DriverAuthState> _subscription;

  @override
  void dispose() {
    _subscription.cancel();
    super.dispose();
  }
}
