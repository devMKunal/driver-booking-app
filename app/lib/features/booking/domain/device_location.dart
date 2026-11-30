import 'package:latlong2/latlong.dart';

abstract interface class DeviceLocation {
  /// Where the phone is now. Asks for permission if Android still lets it ask.
  /// Null when location is off, not allowed, or too slow to answer.
  Future<LatLng?> current();
}
