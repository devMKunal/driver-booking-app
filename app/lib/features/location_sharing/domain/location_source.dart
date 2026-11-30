import 'driver_position.dart';

enum LocationAccess { granted, denied, deniedForever, serviceDisabled }

/// Thrown into the positions stream when access goes away mid-trip,
/// e.g. the driver turns GPS off from the quick settings.
class LocationAccessLost implements Exception {
  const LocationAccessLost(this.access);
  final LocationAccess access;
}

abstract interface class LocationSource {
  /// Checks GPS and permission, and asks for permission if it can still ask.
  Future<LocationAccess> requestAccess();

  /// Same check without ever showing a dialog. Safe to call on every resume.
  Future<LocationAccess> checkAccess();

  /// Positions about every 10 s. While someone listens, Android keeps a
  /// foreground notification up so updates keep coming with the screen off.
  Stream<DriverPosition> positions();

  Future<bool> openAppSettings();

  Future<bool> openLocationSettings();
}
