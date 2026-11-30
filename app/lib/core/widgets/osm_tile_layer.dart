import 'package:flutter_map/flutter_map.dart';
import 'package:material_ui/material_ui.dart';

import '../constants.dart';

/// OSM tiles, plus a small banner when they fail to load. Without it a
/// phone with no internet just showed a grey map and no hint why.
class OsmTileLayer extends StatefulWidget {
  const OsmTileLayer({super.key});

  @override
  State<OsmTileLayer> createState() => _OsmTileLayerState();
}

class _OsmTileLayerState extends State<OsmTileLayer> {
  bool _failed = false;
  // A new key makes flutter_map drop its cached failed tiles and fetch again.
  int _attempt = 0;

  void _onTileError(TileImage tile, Object error, StackTrace? stackTrace) {
    // One failure per tile, so this fires a lot when offline. Only rebuild once.
    if (_failed || !mounted) return;
    setState(() => _failed = true);
  }

  void _retry() => setState(() {
    _failed = false;
    _attempt++;
  });

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: [
        TileLayer(
          key: ValueKey(_attempt),
          urlTemplate: osmTileUrl,
          userAgentPackageName: osmUserAgentPackage,
          errorTileCallback: _onTileError,
        ),
        if (_failed) Positioned(left: 12, right: 12, bottom: 36, child: MapTilesErrorBanner(onRetry: _retry)),
      ],
    );
  }
}

class MapTilesErrorBanner extends StatelessWidget {
  const MapTilesErrorBanner({super.key, required this.onRetry});

  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Card(
      color: scheme.errorContainer,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 4, 4, 4),
        child: Row(
          children: [
            Icon(Icons.cloud_off, size: 20, color: scheme.onErrorContainer),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                "Map didn't load. Check your internet. Pins still work.",
                style: TextStyle(color: scheme.onErrorContainer),
              ),
            ),
            TextButton(onPressed: onRetry, child: const Text('Retry')),
          ],
        ),
      ),
    );
  }
}
