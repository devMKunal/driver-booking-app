import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../../core/domain/place.dart';

/// Opens Google Maps with driving directions. Falls back to the browser if
/// the Maps app isn't installed, since it's a plain https link.
class NavigateButton extends StatelessWidget {
  const NavigateButton({super.key, required this.target, required this.label});

  final Place target;
  final String label;

  Future<void> _open(BuildContext context) async {
    final messenger = ScaffoldMessenger.of(context);
    final uri = Uri.https('www.google.com', '/maps/dir/', {
      'api': '1',
      'destination': '${target.lat},${target.lng}',
      'travelmode': 'driving',
    });
    final ok = await launchUrl(uri, mode: LaunchMode.externalApplication);
    if (!ok) messenger.showSnackBar(const SnackBar(content: Text("Couldn't open Google Maps")));
  }

  @override
  Widget build(BuildContext context) {
    return OutlinedButton.icon(
      onPressed: () => _open(context),
      icon: const Icon(Icons.navigation_outlined),
      label: Text(label),
    );
  }
}
