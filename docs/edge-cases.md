# Edge cases

These are the gaps I found when I read the brief closely, plus the ones that came up while testing, and what the app does about each. The README has the short version.

| Case | What happens |
| --- | --- |
| How do drivers sign up? | They don't. They're seeded, or added with `npm run add-driver`. Unknown numbers are rejected by `linkDriver` and signed out |
| Availability for scheduled bookings | A driver is busy from assignment until they complete. Simple, and I know it's wrong for bookings days ahead |
| Two active trips for one driver | Follows from the busy rule. The backend still rejects Start if another trip is active |
| No driver free | The booking stays Requested and the guest sees "waiting for a driver". On Complete, the freed driver gets the oldest waiting booking in the same transaction |
| `isAvailable` edited by hand | The flag is only a shortcut. `createBooking` checks the driver really has no open booking, skips them if they do and sets the flag back. Completing a trip won't free a driver who still holds another one |
| App killed mid-trip | Sharing follows the active trip in the My Trips stream, and the app opens straight to My Trips when a driver is signed in. Reopening restarts sharing with no taps |
| System back on My Trips mid-trip | Blocked with a snackbar. On Android 11 and older, back on the root route finishes the activity and sharing would die |
| Location permission denied | The trip can still move. A red banner offers Allow, Open settings or Turn on location. Coming back from settings retries once, so a denial doesn't loop the dialog |
| No new GPS fix | Nothing is sent, so the guest's "updated X ago" keeps ageing and the stale warning shows after 30 s |
| Logout during a trip | Warning dialog, then sharing stops before sign-out. The trip stays open on the backend |
| Guest loses the token | Copy and Share on the tracking screen, the last token saved on the phone, and "My last booking" on the start screen. Pasting the whole shared message works too |
| Stale location | "Updated X s ago" under the map. After 30 s with no update it turns orange and the marker goes grey |
| Tracking before start / after completion | Before On the way, only the pickup and drop pins show. After Complete the marker is hidden, the last location is cleared on the server and a completed card replaces the driver card |
| Booking retried after a timeout | One random `requestId` per attempt, checked inside the `createBooking` transaction, so a retry gets the first booking back. Double taps and system back are blocked while the call runs. Editing the form starts a new attempt |
| Status change retried, or double tapped | The server treats a repeat of the current status as a no-op. The app ignores taps on the same trip for a second after a step goes through |
| Location point racing with Complete | `pushLocation` runs in a transaction and rejects the point once the trip isn't active |
| Validation | Same rules in the form and in `createBooking`: required fields, 10 digit Indian mobile, both points set and at least 100 m apart, pickup time not in the past (5 min slack) and within 30 days |
| Offline with nothing cached | Firestore never answers instead of failing. Tracking and My Trips give up after 10 s with "Can't reach the server" and keep listening. An empty list from the cache is ignored, so an offline driver doesn't see "No trips yet" |
| Map tiles fail | A small "Map didn't load" banner with Retry. The pins still work |
| Proof of every status change | `statusHistory` gets `{status, at}` on each change |
| Time zones | Timestamps are UTC everywhere, and only the UI shows local time |
