import 'package:flutter/foundation.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

import '../features/driver_auth/presentation/bloc/driver_auth_bloc.dart';
import '../features/driver_trips/presentation/bloc/driver_trips_bloc.dart';
import '../features/location_sharing/presentation/bloc/location_sharing_bloc.dart';

/// Glue between the three driver blocs, so none of them has to know the others:
/// sign in starts the trips stream, the active trip in that stream drives
/// location sharing, sign out clears both.
///
/// Because sharing follows the stream, an app restart mid-trip needs no extra
/// code: the session comes back, the stream shows the active trip, sharing starts.
class DriverSession extends StatefulWidget {
  const DriverSession({super.key, required this.child});

  final Widget child;

  @override
  State<DriverSession> createState() => _DriverSessionState();
}

class _DriverSessionState extends State<DriverSession> {
  late final AppLifecycleListener _lifecycle;

  @override
  void initState() {
    super.initState();
    // main() waits for the session check before runApp, so a listener would
    // miss the signed in state. Handle it once here.
    _onAuthChanged(context.read<DriverAuthBloc>().state);
    _lifecycle = AppLifecycleListener(
      // Back from the settings page after allowing location, or after turning GPS on.
      onResume: () => context.read<LocationSharingBloc>().add(const LocationSharingRetried()),
    );
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    super.dispose();
  }

  void _onAuthChanged(DriverAuthState state) {
    final trips = context.read<DriverTripsBloc>();
    final driver = state.driver;
    if (state.isSignedIn && driver != null) {
      trips.add(DriverTripsWatchStarted(driver.id));
    } else if (state.status == DriverAuthStatus.signedOut) {
      context.read<LocationSharingBloc>().add(const LocationSharingTripChanged(null));
      trips.add(const DriverTripsCleared());
    }
  }

  @override
  Widget build(BuildContext context) {
    return MultiBlocListener(
      listeners: [
        BlocListener<DriverAuthBloc, DriverAuthState>(
          listenWhen: (previous, current) => previous.isSignedIn != current.isSignedIn,
          listener: (context, state) => _onAuthChanged(state),
        ),
        BlocListener<DriverTripsBloc, DriverTripsState>(
          listenWhen: (previous, current) => previous.activeTrip?.id != current.activeTrip?.id,
          listener: (context, state) {
            debugPrint('[location] active trip: ${state.activeTrip?.id ?? 'none'}');
            context.read<LocationSharingBloc>().add(LocationSharingTripChanged(state.activeTrip?.id));
          },
        ),
      ],
      child: widget.child,
    );
  }
}
