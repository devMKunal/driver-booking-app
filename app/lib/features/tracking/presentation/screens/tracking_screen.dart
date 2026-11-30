import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../app/router.dart';
import '../../../../core/domain/trip_status.dart';
import '../../../../core/widgets/empty_view.dart';
import '../../../../core/widgets/error_view.dart';
import '../../../../core/widgets/loading_view.dart';
import '../../domain/tracked_trip.dart';
import '../bloc/tracking_bloc.dart';
import '../widgets/driver_card.dart';
import '../widgets/token_card.dart';
import '../widgets/trip_summary_card.dart';
import '../widgets/waiting_card.dart';

/// Opens right after booking and from "Track my last booking". The live map
/// goes on this screen in the tracking phase.
class TrackingScreen extends StatelessWidget {
  const TrackingScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Your booking'),
        leading: IconButton(icon: const Icon(Icons.close), onPressed: () => context.go(Routes.home)),
      ),
      body: BlocBuilder<TrackingBloc, TrackingState>(
        builder: (context, state) {
          final trip = state.trip;
          void retry() => context.read<TrackingBloc>().add(const TrackingRetried());
          return switch (state.view) {
            TrackingView.loading => const LoadingView(message: 'Loading your booking'),
            TrackingView.noSavedBooking => EmptyView(
              icon: Icons.history,
              title: 'No booking on this phone yet',
              message: 'Book a driver first, then you can come back to it from here.',
              action: FilledButton(onPressed: () => context.go(Routes.book), child: const Text('Book a driver')),
            ),
            TrackingView.notFound => EmptyView(
              icon: Icons.search_off,
              title: 'Booking not found',
              message: state.message,
              action: FilledButton(onPressed: () => context.go(Routes.home), child: const Text('Back to start')),
            ),
            TrackingView.failure when trip == null => ErrorView(
              message: state.message ?? 'Something went wrong.',
              onRetry: retry,
            ),
            _ => _TripDetails(trip: trip!, error: state.message, onRetry: retry),
          };
        },
      ),
    );
  }
}

class _TripDetails extends StatelessWidget {
  const _TripDetails({required this.trip, required this.error, required this.onRetry});

  final TrackedTrip trip;
  final String? error;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final driver = trip.driver;
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        if (error != null)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: MaterialBanner(
              content: Text('Live updates stopped: $error'),
              actions: [TextButton(onPressed: onRetry, child: const Text('Retry'))],
            ),
          ),
        Row(
          children: [
            Icon(Icons.check_circle, color: Colors.green.shade700),
            const SizedBox(width: 8),
            Text('Booking confirmed', style: theme.textTheme.titleLarge),
            const Spacer(),
            _StatusChip(status: trip.status),
          ],
        ),
        const SizedBox(height: 12),
        TokenCard(reference: trip.reference, trackingToken: trip.trackingToken),
        const SizedBox(height: 12),
        if (trip.isWaitingForDriver) const WaitingForDriverCard() else if (driver != null) DriverCard(driver: driver),
        const SizedBox(height: 12),
        TripSummaryCard(trip: trip),
        const SizedBox(height: 24),
        OutlinedButton(onPressed: () => context.go(Routes.home), child: const Text('Done')),
      ],
    );
  }
}

class _StatusChip extends StatelessWidget {
  const _StatusChip({required this.status});

  final TripStatus status;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final color = switch (status) {
      TripStatus.requested => scheme.tertiary,
      TripStatus.completed => scheme.outline,
      _ => scheme.primary,
    };
    return Chip(
      label: Text(status.label),
      labelStyle: TextStyle(color: color, fontWeight: FontWeight.w600),
      side: BorderSide(color: color),
      visualDensity: VisualDensity.compact,
    );
  }
}
