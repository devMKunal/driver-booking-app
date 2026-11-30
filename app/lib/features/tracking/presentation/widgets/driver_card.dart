import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../domain/assigned_driver.dart';

class DriverCard extends StatelessWidget {
  const DriverCard({super.key, required this.driver});

  final AssignedDriver driver;

  Future<void> _call(BuildContext context) async {
    final messenger = ScaffoldMessenger.of(context);
    final ok = await launchUrl(Uri(scheme: 'tel', path: driver.phone));
    if (!ok) messenger.showSnackBar(SnackBar(content: Text("Couldn't open the dialer. Number: ${driver.phone}")));
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Your driver', style: theme.textTheme.labelLarge?.copyWith(color: theme.colorScheme.primary)),
            const SizedBox(height: 12),
            Row(
              children: [
                CircleAvatar(
                  radius: 26,
                  child: Text(
                    driver.name.isEmpty ? '?' : driver.name[0].toUpperCase(),
                    style: theme.textTheme.titleLarge,
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(driver.name, style: theme.textTheme.titleMedium),
                      const SizedBox(height: 6),
                      NumberPlate(number: driver.vehicleNumber),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            OutlinedButton.icon(
              onPressed: () => _call(context),
              icon: const Icon(Icons.call),
              label: Text('Call ${driver.phone}'),
            ),
          ],
        ),
      ),
    );
  }
}

class NumberPlate extends StatelessWidget {
  const NumberPlate({super.key, required this.number});

  final String number;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border.all(color: Colors.black87, width: 1.5),
        borderRadius: BorderRadius.circular(4),
      ),
      child: Text(
        number.toUpperCase(),
        style: const TextStyle(
          color: Colors.black,
          fontWeight: FontWeight.w700,
          letterSpacing: 1.5,
          fontFamily: 'monospace',
        ),
      ),
    );
  }
}
