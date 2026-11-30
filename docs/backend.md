# Backend notes

Firebase project, everything in `asia-south1`. The app reads live data straight from Firestore streams, but every write goes through one of four callable functions. Clients have no write access at all in the rules.

## Callables

Called with `FirebaseFunctions.instanceFor(region: 'asia-south1').httpsCallable(name)`.

### createBooking (no auth, guest)

```json
{
  "guestName": "Priya Shah",
  "guestPhone": "9876543210",
  "pickup": { "lat": 18.5204, "lng": 73.8567, "label": "Pune Station" },
  "drop":   { "lat": 18.5793, "lng": 73.9089, "label": "Pune Airport" },
  "pickupAt": 1796117400000,
  "requestId": "Zk3_q9-LmP2xYt7wRb4sVa"
}
```

`requestId` is optional, 16 to 64 url-safe chars. The app makes one per booking attempt and reuses it when the guest taps Book again after a failure. If a booking was already made for that id, createBooking returns it (with its current status) instead of making another. The check runs inside the transaction, so two calls racing with the same id still end up with one booking. Reusing an id with a different phone number fails with `already-exists`, so an id can't be used to fish for someone else's tracking token.

`pickupAt` is epoch millis. Phone can be 10 digits, or with +91 / 91 / 0 in front; it's stored as `+91XXXXXXXXXX`.

Returns `{ bookingId, reference, trackingToken, status, pickupAt, driver }`. `status` is `driver_assigned` with a `driver: { name, phone, vehicleNumber }` when someone was free, otherwise `requested` and `driver: null` (the app shows "waiting for a driver").

Bad input fails with `invalid-argument` and `details.fields`, a map of field name to message, so the form can show it under the right field. The server checks the same things the form does: name, 10 digit Indian mobile, both points present, pickup and drop at least 100 m apart, pickup time not in the past (5 min slack) and within 30 days.

### linkDriver (signed in with phone)

Call right after OTP sign-in, no payload. Looks up `drivers` by the phone number on the token. If it's there, saves `authUid` and sets a `driverId` custom claim, and returns `{ driverId, driver }`. If not, `permission-denied` and the app signs out.

The app has to call `getIdToken(true)` after this, otherwise the rules won't see the claim and the My Trips stream gets permission errors.

### updateTripStatus (driver)

`{ bookingId, status }` where status is one of `on_the_way`, `arrived_at_pickup`, `trip_started`, `completed`.

Returns `{ bookingId, status, changed, nextBookingId }`.

- Only the next step is allowed (`failed-precondition` otherwise). Sending the status the trip is already in returns `changed: false` instead of an error, so a retry after a timeout doesn't look like a failure.
- Wrong driver gets `permission-denied`.
- `on_the_way` is rejected if the driver already has another active trip.
- Every change is appended to `statusHistory` and mirrored to the tracking doc.
- On `completed` the tracking doc's `lastLocation` is set back to null. The token never expires, so a finished trip shouldn't keep showing where the driver was.
- On `completed` the driver is freed, unless a booking is waiting. Then the oldest waiting one is assigned to them in the same transaction and its id comes back as `nextBookingId`.

### pushLocation (driver)

`{ bookingId, lat, lng, accuracy? }`. Only accepted while the trip is `on_the_way`, `arrived_at_pickup` or `trip_started`, otherwise `failed-precondition`. The app should stop its timer when it sees that error. Writes a point to `bookings/{id}/locations` and updates `tracking/{token}.lastLocation` and `lastUpdatedAt`.

## Collections

| Collection | Fields | Read |
| --- | --- | --- |
| `drivers/{id}` | name, phone (E.164), vehicleNumber, isAvailable, freeSince, authUid, createdAt, updatedAt | that driver |
| `bookings/{id}` | reference, trackingToken, guestName, guestPhone, pickup, drop, pickupAt, status, statusHistory [{status, at}], driverId, createdAt, updatedAt, completedAt | the assigned driver |
| `bookings/{id}/locations/{auto}` | driverId, lat, lng, accuracy, recordedAt | the assigned driver |
| `bookingRequests/{requestId}` | bookingId, trackingToken, guestPhone, createdAt | nobody |
| `tracking/{token}` | bookingId, reference, status, pickup, drop, pickupAt, driver {name, phone, vehicleNumber} or null, lastLocation {lat, lng} or null (cleared on Complete), lastUpdatedAt, updatedAt | anyone with the token, `get` only |

All times are Firestore Timestamps (UTC).

My Trips query for the app: `bookings.where('driverId', isEqualTo: myId).orderBy('pickupAt')`. The rules only allow a list query that filters on your own driverId, and there's an index for it in `firestore.indexes.json`.

The tracking doc is how "no guest account" works. The token is 32 random url-safe chars, the rules allow `get` but not `list`, so you can't scan for tokens. It also carries pickup and drop so the tracking map can show pins before the driver starts.

## Busy rule

A driver is busy from the moment they're assigned until they complete the trip. `isAvailable` is flipped inside the same transactions that assign and complete, and the free driver who has been free longest (`freeSince`) gets the next booking.

The flag is only a shortcut though. Before picking a driver, createBooking checks that they really have no open booking (`driver_assigned` up to `trip_started`). If the flag says free but a booking says otherwise, that driver is skipped and set back to busy, with a warning in the logs. I added this after flipping a flag by hand in the console during testing, which got a busy driver a second booking. Completing a trip also won't free a driver who somehow still holds another one.

This is simple on purpose. A booking for next week blocks the driver until it's done, which wouldn't work for a real product. Time-slot availability would be the fix.

## Scripts

Both read the project from `--project`, then `GCLOUD_PROJECT`, then `.firebaserc`. Set `FIRESTORE_EMULATOR_HOST=127.0.0.1:8080` to run them against the emulator.

```
npm run seed                 # 2 drivers matching the Auth test numbers
npm run seed -- --reset      # also deletes all bookings, tracking and booking request docs, frees drivers
npm run add-driver -- --name "Asha Rao" --phone 9876543210 --vehicle "KA01 MX 4321"
```

`add-driver` refuses a phone number that's already used, and if a booking is waiting, the new driver gets it straight away.

## Tests

```
npm test                 # status table and validation, no emulator needed
npm run test:emulator    # plus the callables against Firestore + Auth emulators
```
