import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../../app/router.dart';
import '../../../../core/domain/trip_status.dart';
import '../../../../core/format.dart';
import '../../../../core/widgets/empty_view.dart';
import '../../../../core/widgets/error_view.dart';
import '../../../../core/widgets/loading_view.dart';
import '../../../location_sharing/presentation/widgets/location_problem_banner.dart';
import '../../../location_sharing/presentation/widgets/sharing_location_chip.dart';
import '../../domain/driver_trip.dart';
import '../bloc/driver_trips_bloc.dart';
import '../widgets/navigate_button.dart';
import '../widgets/trip_action_button.dart';
import '../widgets/trip_status_chip.dart';

/// Reads its trip from the same live list as My Trips, so a status change
/// from anywhere shows up here too.
class TripDetailScreen extends StatelessWidget {
  const TripDetailScreen({super.key, required this.tripId});

  final String tripId;

  Future<void> _advance(BuildContext context, DriverTrip trip) async {
    final bloc = context.read<DriverTripsBloc>();
    if (trip.nextStatus == TripStatus.completed) {
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Complete this trip?'),
          content: const Text('Location sharing stops and you become free for the next booking.'),
          actions: [
            TextButton(onPressed: () => Navigator.of(context).pop(false), child: const Text('Not yet')),
            TextButton(onPressed: () => Navigator.of(context).pop(true), child: const Text('Complete')),
          ],
        ),
      );
      if (confirmed != true) return;
    }
    bloc.add(DriverTripAdvanced(trip.id));
  }

  @override
  Widget build(BuildContext context) {
    return BlocConsumer<DriverTripsBloc, DriverTripsState>(
      listenWhen: (previous, current) =>
          (current.actionError != null && previous.actionError != current.actionError) ||
          previous.lastChange != current.lastChange,
      listener: (context, state) {
        final messenger = ScaffoldMessenger.of(context)..hideCurrentSnackBar();
        final error = state.actionError;
        if (error != null) {
          messenger.showSnackBar(SnackBar(content: Text(error)));
          return;
        }
        final change = state.lastChange;
        if (change == null || change.bookingId != tripId || change.status != TripStatus.completed) return;
        messenger.showSnackBar(
          SnackBar(
            content: Text(
              change.nextBookingId != null
                  ? 'Trip complete. A waiting booking was just given to you.'
                  : 'Trip complete. You are free for the next booking.',
            ),
          ),
        );
        if (context.canPop()) {
          context.pop();
        } else {
          context.go(Routes.driverTrips);
        }
      },
      builder: (context, state) {
        final trip = state.tripById(tripId);
        if (trip == null) {
          return Scaffold(
            appBar: AppBar(),
            body: switch (state.view) {
              DriverTripsView.ready => const EmptyView(icon: Icons.search_off, title: 'Trip not found'),
              DriverTripsView.failure => ErrorView(
                message: state.message ?? "Couldn't load this trip.",
                onRetry: () => context.read<DriverTripsBloc>().add(const DriverTripsRetried()),
              ),
              _ => const LoadingView(),
            },
          );
        }

        final next = trip.nextStatus;
        final active = state.activeTrip;
        final blocked = next == TripStatus.onTheWay && active != null && active.id != trip.id
            ? 'Finish ${active.reference} first.'
            : null;

        return Scaffold(
          appBar: AppBar(title: Text(trip.reference), actions: const [SharingLocationChip()]),
          body: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              if (trip.isActive) const LocationProblemBanner(),
              _StatusHeader(trip: trip),
              const SizedBox(height: 12),
              _GuestCard(trip: trip),
              const SizedBox(height: 12),
              _RouteCard(trip: trip),
              if (trip.navigationTarget case final target?) ...[
                const SizedBox(height: 12),
                NavigateButton(
                  target: target,
                  label: trip.status == TripStatus.tripStarted ? 'Navigate to drop' : 'Navigate to pickup',
                ),
              ],
            ],
          ),
          bottomNavigationBar: SafeArea(
            minimum: const EdgeInsets.fromLTRB(16, 8, 16, 16),
            child: next == null
                ? const _CompletedNote()
                : TripActionButton(
                    next: next,
                    busy: state.isUpdating(trip.id),
                    blockedReason: blocked,
                    onPressed: () => _advance(context, trip),
                  ),
          ),
        );
      },
    );
  }
}

class _StatusHeader extends StatelessWidget {
  const _StatusHeader({required this.trip});

  final DriverTrip trip;

  static const _steps = [
    TripStatus.driverAssigned,
    TripStatus.onTheWay,
    TripStatus.arrivedAtPickup,
    TripStatus.tripStarted,
    TripStatus.completed,
  ];

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final current = _steps.indexOf(trip.status);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(child: Text('Status', style: Theme.of(context).textTheme.labelLarge)),
                TripStatusChip(status: trip.status),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                for (var i = 0; i < _steps.length; i++) ...[
                  if (i > 0) const SizedBox(width: 4),
                  Expanded(
                    child: Container(
                      height: 6,
                      decoration: BoxDecoration(
                        color: i <= current ? scheme.primary : scheme.surfaceContainerHighest,
                        borderRadius: BorderRadius.circular(3),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _GuestCard extends StatelessWidget {
  const _GuestCard({required this.trip});

  final DriverTrip trip;

  Future<void> _call(BuildContext context) async {
    final messenger = ScaffoldMessenger.of(context);
    final ok = await launchUrl(Uri(scheme: 'tel', path: trip.guestPhone));
    if (!ok) messenger.showSnackBar(SnackBar(content: Text("Couldn't open the dialer. Number: ${trip.guestPhone}")));
  }

  @override
  Widget build(BuildContext context) {
    return Card(
      child: ListTile(
        contentPadding: const EdgeInsets.fromLTRB(16, 8, 8, 8),
        leading: const CircleAvatar(child: Icon(Icons.person)),
        title: Text(trip.guestName),
        subtitle: Text(trip.guestPhone),
        trailing: trip.isCompleted
            ? null
            : IconButton.filledTonal(
                tooltip: 'Call guest',
                icon: const Icon(Icons.call),
                onPressed: () => _call(context),
              ),
      ),
    );
  }
}

class _RouteCard extends StatelessWidget {
  const _RouteCard({required this.trip});

  final DriverTrip trip;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Column(
        children: [
          ListTile(
            leading: Icon(Icons.trip_origin, color: Colors.green.shade700),
            title: const Text('Pickup'),
            subtitle: Text(trip.pickup.label),
          ),
          ListTile(
            leading: Icon(Icons.place, color: Theme.of(context).colorScheme.error),
            title: const Text('Drop'),
            subtitle: Text(trip.drop.label),
          ),
          ListTile(
            leading: const Icon(Icons.schedule),
            title: const Text('Pickup time'),
            subtitle: Text(formatDateTime(trip.pickupAt)),
          ),
        ],
      ),
    );
  }
}

class _CompletedNote extends StatelessWidget {
  const _CompletedNote();

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(Icons.check_circle, color: Colors.green.shade700),
        const SizedBox(width: 8),
        Text('Trip completed', style: Theme.of(context).textTheme.titleMedium),
      ],
    );
  }
}
