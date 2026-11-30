import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

import '../bloc/location_sharing_bloc.dart';

/// Shows up only when a trip is active and the app can't read the location.
class LocationProblemBanner extends StatelessWidget {
  const LocationProblemBanner({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<LocationSharingBloc, LocationSharingState>(
      builder: (context, state) {
        if (!state.hasProblem) return const SizedBox.shrink();
        final (message, action) = switch (state.status) {
          LocationSharingStatus.serviceDisabled => (
            "GPS is off, so your guest can't see where you are.",
            'Turn on location',
          ),
          LocationSharingStatus.permissionDeniedForever => (
            'Location permission is blocked. Allow it in settings so your guest can track you.',
            'Open settings',
          ),
          _ => ("The app needs your location to share it with the guest during the trip.", 'Allow location'),
        };
        final scheme = Theme.of(context).colorScheme;
        return Card(
          color: scheme.errorContainer,
          margin: const EdgeInsets.only(bottom: 12),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(Icons.location_off, color: scheme.onErrorContainer),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(message, style: TextStyle(color: scheme.onErrorContainer)),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Align(
                  alignment: Alignment.centerRight,
                  child: FilledButton.tonal(
                    style: FilledButton.styleFrom(minimumSize: const Size(0, 44)),
                    onPressed: () => context.read<LocationSharingBloc>().add(const LocationSharingFixRequested()),
                    child: Text(action),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
