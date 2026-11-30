/// Tokens from createBooking are 32 url-safe characters. I accept a slightly
/// wider range so an older or hand-made token still works, but nothing that
/// could break a Firestore doc path.
final _tokenPattern = RegExp(r'^[A-Za-z0-9_-]{16,64}$');

String normalizeTrackingToken(String raw) => raw.trim();

// Matches the line the Share button writes ("Tracking token: abc..."), so a
// guest can paste the whole shared message.
final _sharedTokenLine = RegExp(r'tracking token:\s*([A-Za-z0-9_-]{16,64})', caseSensitive: false);

/// The token from a shared message, or the text as it is when it's not one.
String extractTrackingToken(String text) => _sharedTokenLine.firstMatch(text)?.group(1) ?? normalizeTrackingToken(text);

bool isValidTrackingToken(String token) => _tokenPattern.hasMatch(token);

/// Message for the token field, or null when it looks fine.
String? trackingTokenError(String raw) {
  final token = normalizeTrackingToken(raw);
  if (token.isEmpty) return 'Paste the tracking token from your booking.';
  if (!isValidTrackingToken(token)) return "That doesn't look like a tracking token.";
  return null;
}
