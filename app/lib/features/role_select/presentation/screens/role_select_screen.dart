import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../app/router.dart';

class RoleSelectScreen extends StatelessWidget {
  const RoleSelectScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Spacer(),
              Icon(Icons.local_taxi, size: 72, color: theme.colorScheme.primary),
              const SizedBox(height: 16),
              Text('Driver Booking', textAlign: TextAlign.center, style: theme.textTheme.headlineMedium),
              const SizedBox(height: 8),
              Text('Who are you today?', textAlign: TextAlign.center, style: theme.textTheme.bodyLarge),
              const Spacer(),
              _RoleButton(
                icon: Icons.person,
                title: "I'm a guest",
                subtitle: 'Book a driver and track them',
                onTap: () => context.push(Routes.book),
              ),
              const SizedBox(height: 12),
              _RoleButton(
                icon: Icons.drive_eta,
                title: "I'm a driver",
                subtitle: 'Sign in with your phone',
                // go, not push: a pushed driver route sometimes missed the sign-out redirect.
                onTap: () => context.go(Routes.driver),
              ),
              const SizedBox(height: 24),
              Row(
                children: [
                  Expanded(
                    child: TextButton.icon(
                      onPressed: () => context.push(Routes.trackLast),
                      icon: const Icon(Icons.history),
                      label: const Text('My last booking'),
                    ),
                  ),
                  Expanded(
                    child: TextButton.icon(
                      onPressed: () => context.push(Routes.trackEntry),
                      icon: const Icon(Icons.key),
                      label: const Text('Track with a token'),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _RoleButton extends StatelessWidget {
  const _RoleButton({required this.icon, required this.title, required this.subtitle, required this.onTap});

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Row(
            children: [
              Icon(icon, size: 36, color: theme.colorScheme.primary),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: theme.textTheme.titleLarge),
                    Text(subtitle, style: theme.textTheme.bodyMedium),
                  ],
                ),
              ),
              const Icon(Icons.chevron_right),
            ],
          ),
        ),
      ),
    );
  }
}
