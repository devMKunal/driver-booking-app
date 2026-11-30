import 'package:material_ui/material_ui.dart';

/// "Updated 12 s ago" under the map, or a warning once it goes stale.
class LocationFreshnessBar extends StatelessWidget {
  const LocationFreshnessBar({super.key, required this.age, required this.isStale});

  /// Null while the trip is active but no point has come in yet.
  final Duration? age;
  final bool isStale;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final age = this.age;
    final (icon, text, background, foreground) = switch (age) {
      null => (
        Icons.gps_not_fixed,
        "Waiting for the driver's first location",
        theme.colorScheme.surfaceContainerHighest,
        theme.colorScheme.onSurfaceVariant,
      ),
      _ when isStale => (
        Icons.warning_amber_rounded,
        'No location update for ${formatAge(age)}. The driver may have lost signal, '
            'the marker shows where they were last seen.',
        Colors.orange.shade100,
        Colors.orange.shade900,
      ),
      _ => (
        Icons.gps_fixed,
        'Driver location updated ${formatAge(age)} ago',
        theme.colorScheme.primaryContainer,
        theme.colorScheme.onPrimaryContainer,
      ),
    };
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      color: background,
      child: Row(
        children: [
          Icon(icon, size: 20, color: foreground),
          const SizedBox(width: 10),
          Expanded(
            child: Text(text, style: theme.textTheme.bodyMedium?.copyWith(color: foreground)),
          ),
        ],
      ),
    );
  }
}

String formatAge(Duration age) {
  if (age.inSeconds < 60) return '${age.inSeconds} s';
  if (age.inMinutes < 60) return '${age.inMinutes} min';
  return '${age.inHours} h ${age.inMinutes % 60} min';
}
