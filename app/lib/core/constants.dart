import 'package:latlong2/latlong.dart';

const functionsRegion = 'asia-south1';

const osmTileUrl = 'https://tile.openstreetmap.org/{z}/{x}/{y}.png';
// OSM's tile policy wants a real app id in the User-Agent.
const osmUserAgentPackage = 'com.devmkunal.driver_booking';

const defaultMapCenter = LatLng(18.5204, 73.8567);
const defaultMapZoom = 13.0;
