import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

import '../bloc/driver_auth_bloc.dart';

class SignOutButton extends StatelessWidget {
  const SignOutButton({super.key, required this.activeTripReference, required this.beforeSignOut});

  /// Set while a trip is on, so the driver gets a warning first.
  final String? activeTripReference;

  /// Runs before signing out, used to stop location sharing while the
  /// token is still valid.
  final VoidCallback beforeSignOut;

  Future<void> _onPressed(BuildContext context) async {
    final bloc = context.read<DriverAuthBloc>();
    final reference = activeTripReference;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(reference == null ? 'Sign out?' : 'You are on a trip'),
        content: Text(
          reference == null
              ? 'You can sign back in with your phone number any time.'
              : 'Trip $reference is still going. If you sign out, your location stops '
                    'and the guest stops seeing you move. The trip stays open, sign back in to finish it.',
        ),
        actions: [
          TextButton(onPressed: () => Navigator.of(context).pop(false), child: const Text('Cancel')),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(reference == null ? 'Sign out' : 'Sign out anyway'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    beforeSignOut();
    bloc.add(const DriverSignOutRequested());
  }

  @override
  Widget build(BuildContext context) {
    return IconButton(tooltip: 'Sign out', icon: const Icon(Icons.logout), onPressed: () => _onPressed(context));
  }
}
