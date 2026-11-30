import '../domain/place.dart';

// Small readers for callable results and Firestore maps. They throw
// FormatException on bad data so repositories can turn it into a failure
// and nothing above the data layer touches raw maps.

Map<String, Object?> asJsonMap(Object? value) {
  if (value is! Map) throw FormatException('Expected a map, got ${value.runtimeType}');
  return value.map((key, v) => MapEntry(key.toString(), v));
}

String readString(Map<String, Object?> json, String key) {
  final value = json[key];
  if (value is! String) throw FormatException('$key is missing');
  return value;
}

num readNum(Map<String, Object?> json, String key) {
  final value = json[key];
  if (value is! num) throw FormatException('$key is missing');
  return value;
}

Place readPlace(Object? raw) {
  final json = asJsonMap(raw);
  return Place(
    lat: readNum(json, 'lat').toDouble(),
    lng: readNum(json, 'lng').toDouble(),
    label: readString(json, 'label'),
  );
}
