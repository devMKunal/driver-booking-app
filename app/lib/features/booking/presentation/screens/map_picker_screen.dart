import 'package:material_ui/material_ui.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:go_router/go_router.dart';
import 'package:latlong2/latlong.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../../core/constants.dart';
import '../../../../core/domain/place.dart';

enum PlaceKind {
  pickup('Pickup'),
  drop('Drop');

  const PlaceKind(this.label);
  final String label;
}

class MapPickerArgs {
  const MapPickerArgs({required this.kind, this.initial, this.other});

  final PlaceKind kind;
  final Place? initial;

  /// The other end of the trip, shown greyed out for reference.
  final Place? other;
}

/// Tap to drop a pin, name it, confirm. Pops with the chosen [Place].
class MapPickerScreen extends StatefulWidget {
  const MapPickerScreen({super.key, required this.args});

  final MapPickerArgs args;

  @override
  State<MapPickerScreen> createState() => _MapPickerScreenState();
}

class _MapPickerScreenState extends State<MapPickerScreen> {
  late LatLng? _point = widget.args.initial?.latLng;
  late final _label = TextEditingController(text: widget.args.initial?.label ?? '');

  @override
  void dispose() {
    _label.dispose();
    super.dispose();
  }

  void _confirm() {
    final point = _point;
    if (point == null) return;
    final typed = _label.text.trim();
    // No geocoding yet, so an unnamed pin falls back to its coordinates.
    final label = typed.isEmpty
        ? 'Pinned ${point.latitude.toStringAsFixed(5)}, ${point.longitude.toStringAsFixed(5)}'
        : typed;
    context.pop(Place(lat: point.latitude, lng: point.longitude, label: label));
  }

  @override
  Widget build(BuildContext context) {
    final args = widget.args;
    final theme = Theme.of(context);
    final center = _point ?? args.other?.latLng ?? defaultMapCenter;
    final pinColor = args.kind == PlaceKind.pickup ? Colors.green.shade700 : theme.colorScheme.error;

    return Scaffold(
      appBar: AppBar(title: Text('Choose ${args.kind.label.toLowerCase()} point')),
      body: Column(
        children: [
          Expanded(
            child: Stack(
              children: [
                FlutterMap(
                  options: MapOptions(
                    initialCenter: center,
                    initialZoom: defaultMapZoom,
                    onTap: (_, latLng) => setState(() => _point = latLng),
                  ),
                  children: [
                    TileLayer(urlTemplate: osmTileUrl, userAgentPackageName: osmUserAgentPackage),
                    MarkerLayer(
                      markers: [
                        if (args.other != null)
                          Marker(
                            point: args.other!.latLng,
                            width: 36,
                            height: 36,
                            alignment: Alignment.topCenter,
                            child: Icon(Icons.location_on, size: 36, color: theme.colorScheme.outline),
                          ),
                        if (_point != null)
                          Marker(
                            point: _point!,
                            width: 44,
                            height: 44,
                            alignment: Alignment.topCenter,
                            child: Icon(Icons.location_on, size: 44, color: pinColor),
                          ),
                      ],
                    ),
                    RichAttributionWidget(
                      attributions: [
                        TextSourceAttribution(
                          'OpenStreetMap contributors',
                          onTap: () => launchUrl(Uri.parse('https://openstreetmap.org/copyright')),
                        ),
                      ],
                    ),
                  ],
                ),
                if (_point == null)
                  Positioned(
                    top: 12,
                    left: 12,
                    right: 12,
                    child: Card(
                      child: Padding(
                        padding: const EdgeInsets.all(12),
                        child: Text('Tap the map to place the ${args.kind.label.toLowerCase()} pin.'),
                      ),
                    ),
                  ),
              ],
            ),
          ),
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  TextField(
                    controller: _label,
                    maxLength: 200,
                    textCapitalization: TextCapitalization.words,
                    decoration: const InputDecoration(
                      labelText: 'Name this place (optional)',
                      hintText: 'e.g. Pune Station, gate 2',
                      counterText: '',
                    ),
                  ),
                  const SizedBox(height: 12),
                  FilledButton(
                    onPressed: _point == null ? null : _confirm,
                    child: Text('Use this ${args.kind.label.toLowerCase()} point'),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
