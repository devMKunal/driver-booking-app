import 'package:material_ui/material_ui.dart';

class WaitingForDriverCard extends StatelessWidget {
  const WaitingForDriverCard({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          children: [
            const SizedBox.square(dimension: 28, child: CircularProgressIndicator(strokeWidth: 3)),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Waiting for a driver', style: theme.textTheme.titleMedium),
                  const SizedBox(height: 4),
                  Text(
                    'All drivers are busy right now. The next one to finish a trip gets your booking, '
                    'and this screen updates on its own.',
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
