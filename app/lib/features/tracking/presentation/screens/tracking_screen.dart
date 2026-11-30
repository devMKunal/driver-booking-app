import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../app/router.dart';
import '../../../../core/widgets/empty_view.dart';
import '../../../../core/widgets/error_view.dart';
import '../../../../core/widgets/loading_view.dart';
import '../bloc/tracking_bloc.dart';
import '../widgets/completed_card.dart';
import '../widgets/driver_card.dart';
import '../widgets/location_freshness_bar.dart';
import '../widgets/status_header.dart';
import '../widgets/token_card.dart';
import '../widgets/tracking_map.dart';
import '../widgets/trip_summary_card.dart';
import '../widgets/waiting_card.dart';

/// Opens right after booking, from a pasted token and from "Track my last
/// booking". Everything on it comes from one live tracking doc.
class TrackingScreen extends StatelessWidget {
  const TrackingScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Track booking'),
        leading: IconButton(icon: const Icon(Icons.close), onPressed: () => context.go(Routes.home)),
      ),
      body: BlocBuilder<TrackingBloc, TrackingState>(
        builder: (context, state) {
          void retry() => context.read<TrackingBloc>().add(const TrackingRetried());
          return switch (state.view) {
            TrackingView.loading => const LoadingView(message: 'Loading your booking'),
            TrackingView.noSavedBooking => EmptyView(
              icon: Icons.history,
              title: 'No booking on this phone yet',
              message: 'Book a driver first, or track a booking with its token.',
              action: FilledButton(onPressed: () => context.go(Routes.book), child: const Text('Book a driver')),
            ),
            TrackingView.notFound => EmptyView(
              icon: Icons.search_off,
              title: 'Booking not found',
              message: 'Check the token and try again. ${state.message ?? ''}'.trim(),
              action: FilledButton(
                onPressed: () => context.go(Routes.trackEntry),
                child: const Text('Enter another token'),
              ),
            ),
            TrackingView.failure when state.trip == null => ErrorView(
              message: state.message ?? 'Something went wrong.',
              onRetry: retry,
            ),
            _ => _TrackingBody(state: state, onRetry: retry),
          };
        },
      ),
    );
  }
}

class _TrackingBody extends StatelessWidget {
  const _TrackingBody({required this.state, required this.onRetry});

  final TrackingState state;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final trip = state.trip!;
    final driver = trip.driver;
    final error = state.view == TrackingView.failure ? state.message : null;
    final mapHeight = MediaQuery.sizeOf(context).height * 0.42;

    return Column(
      children: [
        if (error != null)
          MaterialBanner(
            content: Text('Live updates stopped: $error'),
            actions: [TextButton(onPressed: onRetry, child: const Text('Retry'))],
          ),
        SizedBox(
          height: mapHeight,
          child: TrackingMap(trip: trip, isStale: state.isLocationStale),
        ),
        if (trip.tracksDriver) LocationFreshnessBar(age: state.locationAge, isStale: state.isLocationStale),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              StatusHeader(status: trip.status, reference: trip.reference),
              const SizedBox(height: 12),
              if (trip.isCompleted)
                TripCompletedCard(driver: driver)
              else if (trip.isWaitingForDriver)
                const WaitingForDriverCard()
              else if (driver != null)
                DriverCard(driver: driver),
              const SizedBox(height: 12),
              TripSummaryCard(trip: trip),
              const SizedBox(height: 12),
              TokenCard(reference: trip.reference, trackingToken: trip.trackingToken),
              const SizedBox(height: 24),
              OutlinedButton(onPressed: () => context.go(Routes.home), child: const Text('Done')),
            ],
          ),
        ),
      ],
    );
  }
}
