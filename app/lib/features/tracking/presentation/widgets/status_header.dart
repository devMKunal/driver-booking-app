import 'package:material_ui/material_ui.dart';

import '../../../../core/domain/trip_status.dart';

class StatusHeader extends StatelessWidget {
  const StatusHeader({super.key, required this.status, required this.reference});

  final TripStatus status;
  final String reference;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final (icon, headline) = switch (status) {
      TripStatus.requested => (Icons.hourglass_top, 'Looking for a driver'),
      TripStatus.driverAssigned => (Icons.check_circle, 'Driver assigned'),
      TripStatus.onTheWay => (Icons.directions_car, 'Driver is on the way'),
      TripStatus.arrivedAtPickup => (Icons.emoji_people, 'Driver is at the pickup'),
      TripStatus.tripStarted => (Icons.route, 'On the way to your drop'),
      TripStatus.completed => (Icons.flag, 'Trip completed'),
    };
    final color = switch (status) {
      TripStatus.requested => scheme.tertiary,
      TripStatus.completed => scheme.outline,
      _ => scheme.primary,
    };
    return Row(
      children: [
        Icon(icon, color: color),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(headline, style: theme.textTheme.titleLarge),
              Text('Booking $reference', style: theme.textTheme.bodySmall),
            ],
          ),
        ),
        Chip(
          label: Text(status.label),
          labelStyle: TextStyle(color: color, fontWeight: FontWeight.w600),
          side: BorderSide(color: color),
          visualDensity: VisualDensity.compact,
        ),
      ],
    );
  }
}
