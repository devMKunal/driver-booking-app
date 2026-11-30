import 'package:material_ui/material_ui.dart';

import '../../../../core/format.dart';
import '../../domain/driver_trip.dart';
import 'trip_status_chip.dart';

class TripCard extends StatelessWidget {
  const TripCard({super.key, required this.trip, required this.onTap, this.highlighted = false});

  final DriverTrip trip;
  final VoidCallback onTap;
  final bool highlighted;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = trip.isCompleted;
    return Card(
      clipBehavior: Clip.antiAlias,
      color: highlighted ? theme.colorScheme.primaryContainer : null,
      child: InkWell(
        onTap: onTap,
        child: Opacity(
          opacity: muted ? 0.6 : 1,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(child: Text(trip.guestName, style: theme.textTheme.titleMedium)),
                    TripStatusChip(status: trip.status),
                  ],
                ),
                const SizedBox(height: 4),
                Text('${trip.reference} · ${formatDateTime(trip.pickupAt)}', style: theme.textTheme.bodySmall),
                const SizedBox(height: 12),
                _Stop(icon: Icons.trip_origin, color: Colors.green.shade700, label: trip.pickup.label),
                const SizedBox(height: 6),
                _Stop(icon: Icons.place, color: theme.colorScheme.error, label: trip.drop.label),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Stop extends StatelessWidget {
  const _Stop({required this.icon, required this.color, required this.label});

  final IconData icon;
  final Color color;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(icon, size: 18, color: color),
        const SizedBox(width: 8),
        Expanded(child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis)),
      ],
    );
  }
}
