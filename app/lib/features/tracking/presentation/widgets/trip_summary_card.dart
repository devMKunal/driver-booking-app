import 'package:material_ui/material_ui.dart';

import '../../../../core/format.dart';
import '../../domain/tracked_trip.dart';

class TripSummaryCard extends StatelessWidget {
  const TripSummaryCard({super.key, required this.trip});

  final TrackedTrip trip;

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
