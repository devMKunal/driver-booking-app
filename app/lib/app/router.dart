import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../features/booking/presentation/bloc/booking_bloc.dart';
import '../features/booking/presentation/screens/booking_form_screen.dart';
import '../features/booking/presentation/screens/map_picker_screen.dart';
import '../features/role_select/presentation/screens/role_select_screen.dart';
import '../features/tracking/presentation/bloc/tracking_bloc.dart';
import '../features/tracking/presentation/screens/tracking_screen.dart';
import 'di.dart';

abstract final class Routes {
  static const home = '/';
  static const book = '/book';
  static const pickPlace = '/pick-place';
  static const trackLast = '/track';
  static String track(String token) => '/track/$token';
}

GoRouter buildRouter() {
  return GoRouter(
    initialLocation: Routes.home,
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
            builder: (context, state) => BlocProvider(
              create: (_) => sl<TrackingBloc>()..add(const TrackingLastBookingRequested()),
              child: const TrackingScreen(),
            ),
            routes: [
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
      // Top level on purpose: pushing it keeps the form screen (and its bloc)
      // underneath, so the picked place comes back to the same form.
      GoRoute(
        path: Routes.pickPlace,
        builder: (context, state) {
          final extra = state.extra;
          return MapPickerScreen(args: extra is MapPickerArgs ? extra : const MapPickerArgs(kind: PlaceKind.pickup));
        },
      ),
    ],
  );
}
