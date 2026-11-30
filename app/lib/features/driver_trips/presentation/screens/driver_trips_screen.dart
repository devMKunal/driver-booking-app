import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../app/router.dart';
import '../../../../core/widgets/empty_view.dart';
import '../../../../core/widgets/error_view.dart';
import '../../../../core/widgets/loading_view.dart';
import '../../../driver_auth/presentation/bloc/driver_auth_bloc.dart';
import '../../../driver_auth/presentation/widgets/sign_out_button.dart';
import '../../../location_sharing/presentation/bloc/location_sharing_bloc.dart';
import '../../../location_sharing/presentation/widgets/location_problem_banner.dart';
import '../../../location_sharing/presentation/widgets/sharing_location_chip.dart';
import '../../domain/driver_trip.dart';
import '../bloc/driver_trips_bloc.dart';
import '../widgets/trip_card.dart';

class DriverTripsScreen extends StatelessWidget {
  const DriverTripsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final driverName = context.select((DriverAuthBloc bloc) => bloc.state.driver?.name) ?? '';
    final activeReference = context.select((DriverTripsBloc bloc) => bloc.state.activeTrip?.reference);
    // The router redirect should handle sign-out too, but navigating here as
    // well means sign-out always ends on the sign-in screen whatever the stack.
    return BlocListener<DriverAuthBloc, DriverAuthState>(
      listenWhen: (previous, current) => previous.isSignedIn && !current.isSignedIn,
      listener: (context, state) => context.go(Routes.driverSignIn),
      // My Trips is the root route. On Android 11 and older, back here
      // finishes the activity, the Dart side dies and the guest stops getting
      // location. So during a trip back does nothing but say why. Home still
      // leaves the app with sharing running.
      child: PopScope(
        canPop: activeReference == null,
        onPopInvokedWithResult: (didPop, _) {
          if (didPop) return;
          ScaffoldMessenger.of(context)
            ..hideCurrentSnackBar()
            ..showSnackBar(
              const SnackBar(
                content: Text(
                  'A trip is on, so the app stays open to keep sharing your location. '
                  'Use your phone\'s Home button to switch apps.',
                ),
              ),
            );
        },
        child: Scaffold(
          appBar: AppBar(
            leading: IconButton(
              tooltip: 'Start screen',
              icon: const Icon(Icons.home_outlined),
              onPressed: () => context.go(Routes.home),
            ),
            title: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('My trips'),
                if (driverName.isNotEmpty) Text(driverName, style: Theme.of(context).textTheme.bodySmall),
              ],
            ),
            actions: [
              const SharingLocationChip(),
              SignOutButton(
                activeTripReference: activeReference,
                beforeSignOut: () => context.read<LocationSharingBloc>().add(const LocationSharingTripChanged(null)),
              ),
            ],
          ),
          body: BlocBuilder<DriverTripsBloc, DriverTripsState>(
            builder: (context, state) {
              void retry() => context.read<DriverTripsBloc>().add(const DriverTripsRetried());
              return switch (state.view) {
                // Idle only happens around sign-in and sign-out, no trips to talk about.
                DriverTripsView.idle => const LoadingView(),
                DriverTripsView.loading => const LoadingView(message: 'Loading your trips'),
                DriverTripsView.failure when state.trips.isEmpty => ErrorView(
                  message: state.message ?? "Couldn't load your trips.",
                  onRetry: retry,
                ),
                _ when state.trips.isEmpty => const EmptyView(
                  icon: Icons.event_available,
                  title: 'No trips yet',
                  message: 'When a guest books and you are free, the trip shows up here on its own.',
                ),
                _ => _TripList(state: state, onRetry: retry),
              };
            },
          ),
        ),
      ),
    );
  }
}

class _TripList extends StatelessWidget {
  const _TripList({required this.state, required this.onRetry});

  final DriverTripsState state;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final active = state.activeTrip;
    final upcoming = state.upcoming;
    final completed = state.completed;
    void open(DriverTrip trip) => context.push(Routes.driverTrip(trip.id));

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        if (state.view == DriverTripsView.failure)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: MaterialBanner(
              content: Text('Live updates stopped: ${state.message}'),
              actions: [TextButton(onPressed: onRetry, child: const Text('Retry'))],
            ),
          ),
        if (active != null) ...[
          const LocationProblemBanner(),
          const _SectionTitle('Current trip'),
          TripCard(trip: active, highlighted: true, onTap: () => open(active)),
          const SizedBox(height: 20),
        ],
        if (upcoming.isNotEmpty) ...[
          const _SectionTitle('Up next'),
          for (final trip in upcoming) ...[TripCard(trip: trip, onTap: () => open(trip)), const SizedBox(height: 12)],
          const SizedBox(height: 8),
        ],
        if (active == null && upcoming.isEmpty)
          const Padding(
            padding: EdgeInsets.only(bottom: 20),
            child: Text('Nothing to do right now. New bookings show up here on their own.'),
          ),
        if (completed.isNotEmpty) ...[
          const _SectionTitle('Completed'),
          for (final trip in completed) ...[TripCard(trip: trip, onTap: () => open(trip)), const SizedBox(height: 12)],
        ],
      ],
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Text(text, style: Theme.of(context).textTheme.titleSmall),
    );
  }
}
