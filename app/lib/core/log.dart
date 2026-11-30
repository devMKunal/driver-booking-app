import 'package:flutter/foundation.dart';

/// Debug-only logging. debugPrint still prints in release builds, and some of
/// these lines carry the driver's coordinates.
void devLog(String message) {
  if (kDebugMode) debugPrint(message);
}
