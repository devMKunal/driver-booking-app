import 'package:material_ui/material_ui.dart';

import '../../domain/assigned_driver.dart';

class TripCompletedCard extends StatelessWidget {
  const TripCompletedCard({super.key, this.driver});

  final AssignedDriver? driver;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final driver = this.driver;
    return Card(
      color: theme.colorScheme.secondaryContainer,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          children: [
            Icon(Icons.flag_circle, size: 40, color: theme.colorScheme.onSecondaryContainer),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('You have reached your drop', style: theme.textTheme.titleMedium),
                  const SizedBox(height: 4),
                  Text(
                    driver == null
                        ? 'Thanks for riding with us.'
                        : 'Driven by ${driver.name} (${driver.vehicleNumber}). Thanks for riding with us.',
                    style: theme.textTheme.bodyMedium,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
