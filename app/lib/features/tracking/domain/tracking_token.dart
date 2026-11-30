/// Tokens from createBooking are 32 url-safe characters. I accept a slightly
/// wider range so an older or hand-made token still works, but nothing that
/// could break a Firestore doc path.
final _tokenPattern = RegExp(r'^[A-Za-z0-9_-]{16,64}$');

String normalizeTrackingToken(String raw) => raw.trim();

bool isValidTrackingToken(String token) => _tokenPattern.hasMatch(token);

/// Message for the token field, or null when it looks fine.
String? trackingTokenError(String raw) {
  final token = normalizeTrackingToken(raw);
  if (token.isEmpty) return 'Paste the tracking token from your booking.';
  if (!isValidTrackingToken(token)) return "That doesn't look like a tracking token.";
  return null;
}
