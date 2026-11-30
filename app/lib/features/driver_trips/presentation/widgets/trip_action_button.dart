import 'package:material_ui/material_ui.dart';

import '../../../../core/domain/trip_status.dart';

/// The one big button at the bottom of a trip. [next] is the status it moves to.
class TripActionButton extends StatelessWidget {
  const TripActionButton({
    super.key,
    required this.next,
    required this.busy,
    required this.onPressed,
    this.blockedReason,
  });

  final TripStatus next;
  final bool busy;
  final VoidCallback onPressed;

  /// Why the button is disabled, shown above it.
  final String? blockedReason;

  static (String, String, IconData) _copy(TripStatus next) => switch (next) {
    TripStatus.onTheWay => ('Start', 'Head to the pickup. Your location is shared from now.', Icons.play_arrow),
    TripStatus.arrivedAtPickup => ('Arrived', "Tap when you're at the pickup point.", Icons.pin_drop),
    TripStatus.tripStarted => ('Start trip', 'Guest is in the car.', Icons.directions_car),
    TripStatus.completed => ('Complete', 'Dropped the guest off.', Icons.flag),
    _ => (next.label, '', Icons.arrow_forward),
  };

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final (label, hint, icon) = _copy(next);
    final reason = blockedReason;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          reason ?? hint,
          textAlign: TextAlign.center,
          style: theme.textTheme.bodySmall?.copyWith(color: reason != null ? theme.colorScheme.error : null),
        ),
        const SizedBox(height: 8),
        FilledButton.icon(
          style: FilledButton.styleFrom(
            minimumSize: const Size.fromHeight(64),
            textStyle: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700),
          ),
          onPressed: busy || reason != null ? null : onPressed,
          icon: busy
              ? const SizedBox.square(dimension: 22, child: CircularProgressIndicator(strokeWidth: 2.5))
              : Icon(icon, size: 28),
          label: Text(label),
        ),
      ],
    );
  }
}
