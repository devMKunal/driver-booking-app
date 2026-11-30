import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';

import '../../../core/log.dart';
import '../domain/device_location.dart';

class GeolocatorDeviceLocation implements DeviceLocation {
  // A fix from a few minutes ago is close enough to centre a map, and it
  // comes back instantly instead of waiting for GPS.
  static const _maxLastKnownAge = Duration(minutes: 5);
  static const _fixTimeout = Duration(seconds: 8);

  @override
  Future<LatLng?> current() async {
    try {
      if (!await Geolocator.isLocationServiceEnabled()) return null;
      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) permission = await Geolocator.requestPermission();
      if (permission != LocationPermission.whileInUse && permission != LocationPermission.always) return null;

      final last = await Geolocator.getLastKnownPosition();
      if (last != null && DateTime.now().difference(last.timestamp) < _maxLastKnownAge) {
        return LatLng(last.latitude, last.longitude);
      }
      final fix = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(accuracy: LocationAccuracy.medium, timeLimit: _fixTimeout),
      );
      return LatLng(fix.latitude, fix.longitude);
    } on Exception catch (e) {
      devLog('[map_picker] no location: $e');
      return null;
    }
  }
}
