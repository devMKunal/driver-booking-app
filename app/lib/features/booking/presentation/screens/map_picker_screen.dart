import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:go_router/go_router.dart';
import 'package:latlong2/latlong.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../../core/constants.dart';
import '../../../../core/domain/place.dart';
import '../../../../core/widgets/osm_tile_layer.dart';
import '../bloc/map_picker_bloc.dart';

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

/// Tap to drop a pin, or use the phone's location, name it, confirm. Pops
/// with the chosen [Place]. Expects a [MapPickerBloc] above it.
class MapPickerScreen extends StatefulWidget {
  const MapPickerScreen({super.key, required this.args});

  final MapPickerArgs args;

  @override
  State<MapPickerScreen> createState() => _MapPickerScreenState();
}

class _MapPickerScreenState extends State<MapPickerScreen> {
  final _map = MapController();
  late final _label = TextEditingController(text: widget.args.initial?.label ?? '');

  @override
  void dispose() {
    _label.dispose();
    _map.dispose();
    super.dispose();
  }

  void _confirm(LatLng point) {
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
    // The bloc only knows the phone's location once it answers, so the map
    // opens here first and moves when the bloc asks it to.
    final center = args.initial?.latLng ?? args.other?.latLng ?? defaultMapCenter;
    final pinColor = args.kind == PlaceKind.pickup ? Colors.green.shade700 : theme.colorScheme.error;
    final kind = args.kind.label.toLowerCase();

    return MultiBlocListener(
      listeners: [
        BlocListener<MapPickerBloc, MapPickerState>(
          listenWhen: (previous, current) => previous.cameraMoves != current.cameraMoves,
          listener: (context, state) {
            final target = state.camera;
            if (target != null) _map.move(target, defaultMapZoom + 2);
          },
        ),
        BlocListener<MapPickerBloc, MapPickerState>(
          listenWhen: (previous, current) => previous.buttonFailures != current.buttonFailures,
          listener: (context, state) => ScaffoldMessenger.of(context)
            ..hideCurrentSnackBar()
            ..showSnackBar(
              const SnackBar(
                content: Text("Couldn't get your location. Check that location is on and allowed for this app."),
              ),
            ),
        ),
      ],
      child: BlocBuilder<MapPickerBloc, MapPickerState>(
        builder: (context, state) {
          final point = state.point;
          final myLocation = state.myLocation;
          return Scaffold(
            appBar: AppBar(title: Text('Choose $kind point')),
            body: Column(
              children: [
                Expanded(
                  child: Stack(
                    children: [
                      FlutterMap(
                        mapController: _map,
                        options: MapOptions(
                          initialCenter: center,
                          initialZoom: defaultMapZoom,
                          onTap: (_, latLng) => context.read<MapPickerBloc>().add(MapPickerTapped(latLng)),
                        ),
                        children: [
                          const OsmTileLayer(),
                          MarkerLayer(
                            markers: [
                              if (myLocation != null)
                                Marker(point: myLocation, width: 22, height: 22, child: const _MyLocationDot()),
                              if (args.other != null)
                                Marker(
                                  point: args.other!.latLng,
                                  width: 36,
                                  height: 36,
                                  alignment: Alignment.topCenter,
                                  child: Icon(Icons.location_on, size: 36, color: theme.colorScheme.outline),
                                ),
                              if (point != null)
                                Marker(
                                  point: point,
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
                      if (point == null)
                        Positioned(
                          top: 12,
                          left: 12,
                          right: 12,
                          child: Card(
                            child: Padding(
                              padding: const EdgeInsets.all(12),
                              child: Text('Tap the map to place the $kind pin, or use your location.'),
                            ),
                          ),
                        ),
                      Positioned(
                        right: 12,
                        bottom: 56,
                        child: FloatingActionButton.small(
                          heroTag: null,
                          tooltip: 'Use my location',
                          onPressed: () => context.read<MapPickerBloc>().add(const MapPickerMyLocationPressed()),
                          child: state.myLocationStatus == MyLocationStatus.locating
                              ? const SizedBox.square(dimension: 18, child: CircularProgressIndicator(strokeWidth: 2))
                              : const Icon(Icons.my_location),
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
                          onPressed: point == null ? null : () => _confirm(point),
                          child: Text('Use this $kind point'),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _MyLocationDot extends StatelessWidget {
  const _MyLocationDot();

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: Colors.blue.shade600,
        shape: BoxShape.circle,
        border: Border.all(color: Colors.white, width: 3),
        boxShadow: const [BoxShadow(color: Colors.black26, blurRadius: 4)],
      ),
    );
  }
}
