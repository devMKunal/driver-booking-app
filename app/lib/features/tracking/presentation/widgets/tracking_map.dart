import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../../core/constants.dart';
import '../../domain/tracked_trip.dart';

/// Pickup and drop pins, plus the driver marker while the trip is active.
class TrackingMap extends StatefulWidget {
  const TrackingMap({super.key, required this.trip, required this.isStale});

  final TrackedTrip trip;
  final bool isStale;

  @override
  State<TrackingMap> createState() => _TrackingMapState();
}

class _TrackingMapState extends State<TrackingMap> {
  final _controller = MapController();
  bool _mapReady = false;

  List<LatLng> get _points => [
    widget.trip.pickup.latLng,
    widget.trip.drop.latLng,
    if (widget.trip.visibleDriverLocation case final driver?) driver.latLng,
  ];

  CameraFit get _fit =>
      CameraFit.coordinates(coordinates: _points, padding: const EdgeInsets.fromLTRB(48, 48, 48, 64), maxZoom: 16);

  @override
  void didUpdateWidget(TrackingMap old) {
    super.didUpdateWidget(old);
    // Refit once when the driver first shows up, so the marker isn't off
    // screen. After that I leave the camera alone, since the guest may be
    // panning around, and the button brings everything back.
    final appeared = old.trip.visibleDriverLocation == null && widget.trip.visibleDriverLocation != null;
    if (appeared && _mapReady) _controller.fitCamera(_fit);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final trip = widget.trip;
    final driver = trip.visibleDriverLocation;
    return Stack(
      children: [
        FlutterMap(
          mapController: _controller,
          options: MapOptions(
            initialCameraFit: _fit,
            onMapReady: () => _mapReady = true,
            interactionOptions: const InteractionOptions(flags: InteractiveFlag.all & ~InteractiveFlag.rotate),
          ),
          children: [
            TileLayer(urlTemplate: osmTileUrl, userAgentPackageName: osmUserAgentPackage),
            MarkerLayer(
              markers: [
                _pin(trip.pickup.latLng, Icons.trip_origin, Colors.green.shade700),
                _pin(trip.drop.latLng, Icons.location_on, theme.colorScheme.error),
                if (driver != null)
                  Marker(
                    point: driver.latLng,
                    width: 44,
                    height: 44,
                    child: _DriverMarker(isStale: widget.isStale),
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
        Positioned(
          right: 12,
          top: 12,
          child: FloatingActionButton.small(
            heroTag: null,
            tooltip: 'Show the whole trip',
            onPressed: () => _controller.fitCamera(_fit),
            child: const Icon(Icons.center_focus_strong),
          ),
        ),
      ],
    );
  }

  Marker _pin(LatLng point, IconData icon, Color color) {
    final isPickup = icon == Icons.trip_origin;
    return Marker(
      point: point,
      width: 40,
      height: 40,
      alignment: isPickup ? Alignment.center : Alignment.topCenter,
      child: Icon(icon, size: isPickup ? 28 : 40, color: color),
    );
  }
}

class _DriverMarker extends StatelessWidget {
  const _DriverMarker({required this.isStale});

  final bool isStale;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final color = isStale ? scheme.outline : scheme.primary;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: color,
        shape: BoxShape.circle,
        border: Border.all(color: Colors.white, width: 3),
        boxShadow: const [BoxShadow(blurRadius: 6, color: Colors.black26)],
      ),
      child: Icon(Icons.local_taxi, color: scheme.onPrimary, size: 22),
    );
  }
}
