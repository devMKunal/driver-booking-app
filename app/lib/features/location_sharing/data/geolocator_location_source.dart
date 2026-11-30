import 'package:flutter/foundation.dart';
import 'package:geolocator/geolocator.dart';
import 'package:permission_handler/permission_handler.dart' show Permission, PermissionActions;

import '../domain/driver_position.dart';
import '../domain/location_source.dart';

class GeolocatorLocationSource implements LocationSource {
  static const updateInterval = Duration(seconds: 10);

  @override
  Future<LocationAccess> requestAccess() async {
    if (!await Geolocator.isLocationServiceEnabled()) return LocationAccess.serviceDisabled;
    var permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
    }
    final access = switch (permission) {
      LocationPermission.always || LocationPermission.whileInUse => LocationAccess.granted,
      LocationPermission.deniedForever => LocationAccess.deniedForever,
      _ => LocationAccess.denied,
    };
    // Android 13+ hides the foreground notification without this. Sharing
    // works either way, so the answer doesn't matter. Below 13 it's a no-op.
    if (access == LocationAccess.granted) await Permission.notification.request();
    debugPrint('[location] access $access');
    return access;
  }

  @override
  Future<LocationAccess> checkAccess() async {
    if (!await Geolocator.isLocationServiceEnabled()) return LocationAccess.serviceDisabled;
    return switch (await Geolocator.checkPermission()) {
      LocationPermission.always || LocationPermission.whileInUse => LocationAccess.granted,
      LocationPermission.deniedForever => LocationAccess.deniedForever,
      _ => LocationAccess.denied,
    };
  }

  @override
  Stream<DriverPosition> positions() {
    final settings = AndroidSettings(
      accuracy: LocationAccuracy.high,
      intervalDuration: updateInterval,
      // A foreground service is what keeps the stream alive with the screen
      // off. "While in use" permission is enough for it, no background permission.
      foregroundNotificationConfig: const ForegroundNotificationConfig(
        notificationTitle: 'Sharing your location',
        notificationText: 'Your guest can see where you are until the trip is complete.',
        notificationChannelName: 'Trip location',
        enableWakeLock: true,
        setOngoing: true,
      ),
    );
    return Geolocator.getPositionStream(locationSettings: settings)
        .map((p) {
          debugPrint('[location] fix ${p.latitude}, ${p.longitude} (±${p.accuracy.round()} m)');
          return DriverPosition(lat: p.latitude, lng: p.longitude, accuracy: p.accuracy);
        })
        .handleError(
          (Object e) => throw switch (e) {
            LocationServiceDisabledException() => const LocationAccessLost(LocationAccess.serviceDisabled),
            PermissionDeniedException() => const LocationAccessLost(LocationAccess.denied),
            _ => e,
          },
        );
  }

  @override
  Future<bool> openAppSettings() => Geolocator.openAppSettings();

  @override
  Future<bool> openLocationSettings() => Geolocator.openLocationSettings();
}
