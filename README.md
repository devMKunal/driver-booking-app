# Driver Booking & Live Tracking

A guest books a driver, the backend assigns a free one, the driver signs in with an OTP and runs the trip while the app sends GPS every 10 s, and the guest watches the car move on a map. One Android Flutter app (guest side and driver side) and a Firebase backend (Auth, Firestore, Cloud Functions in TypeScript).

- Demo video: https://drive.google.com/file/d/1npvrmFIWDX9NkhxIyOqOR65j66ufnmVr/view?usp=sharing
- APK: https://drive.google.com/file/d/1nQ03B_BesdkN9qI2wYwzGrO-cSwbFJUO/view?usp=sharing

## Try it in 5 minutes

The APK talks to my deployed Firebase project, so you don't need to set anything up to try it.

1. Install the APK on two Android devices, or one device and an emulator.
2. On the first one, tap **I'm a guest**, fill the form, pick pickup and drop on the map and book. You land on the tracking screen with the reference and tracking token, and the assigned driver's name, phone and plate.
3. On the second one, tap **I'm a driver** and sign in with one of these:

   | Driver | Phone | OTP |
   | --- | --- | --- |
   | Ramesh Kumar | 99999 00001 | 123456 |
   | Suresh Patil | 99999 00002 | 123456 |

   These are Firebase Auth test numbers, so no SMS goes out and the code never changes. Any number that isn't in the `drivers` collection gets "This number isn't registered as a driver".
4. The booking is in My Trips. Tap **Start**, allow location, and watch the guest's map. Then Arrived, Start trip, Complete.

Bookings go to whichever driver has been free longest, so if Ramesh doesn't have it, sign in as Suresh. If both are busy from earlier tries, the booking waits as "Requested" until one of them completes a trip. Running the whole thing yourself is under [Setup](#setup).

## How it works

The app reads live data straight from Firestore streams, but anything that changes data goes through one of four callable functions. The security rules don't let a client write anything at all.

```
 Guest side                                Driver side
 book, track by token                      OTP, My Trips, GPS
     |        ^                                |        ^
     | call   | stream tracking/{token}        | call   | stream bookings where driverId == me
     v        |                                v        |
 +---------------- Cloud Functions (asia-south1) -----------+
 | createBooking   linkDriver   updateTripStatus   pushLocation |
 +----------------------------+-----------------------------+
                              | all writes (admin SDK)
                              v
 +------------------------ Firestore -----------------------+
 | drivers    bookings (+ locations)    tracking/{token}     |
 +----------------------------------------------------------+
```

1. Guest books. `createBooking` validates the input, picks a free driver inside a transaction, marks them busy and writes a `tracking/{token}` doc.
2. Driver signs in with phone + OTP. `linkDriver` checks the number against `drivers` and puts a `driverId` claim on the token. My Trips is a live query on bookings with that driverId.
3. Driver taps Start. `updateTripStatus` moves the trip to `on_the_way` and the app starts sending GPS through `pushLocation` every 10 s, with a foreground notification.
4. The guest's tracking screen streams the tracking doc, so the status, the marker and "updated X s ago" update by themselves.
5. Arrived, Start trip, Complete. On Complete sharing stops, the driver is free again (or gets the oldest waiting booking straight away), and the guest sees the trip as completed.

Statuses: `requested` → `driver_assigned` → `on_the_way` → `arrived_at_pickup` → `trip_started` → `completed`.

## Repo layout

```
app/                    Flutter app (Android)
functions/              Cloud Functions, seed and add-driver scripts, backend tests
firestore.rules
firestore.indexes.json
firebase.json           functions, rules, emulators
docs/                   backend notes, release APK steps, the full edge case list
```

Each feature in `app/lib/features/` has `data/`, `domain/` and `presentation/{bloc,screens,widgets}`. The features are `role_select`, `booking`, `tracking`, `driver_auth`, `driver_trips` and `location_sharing`. Shared bits (TripStatus, Place, Result, failures, loading/empty/error widgets) are in `core/`, and the router, DI and theme are in `app/`.

Screens only talk to blocs, blocs only know domain models and repository interfaces, and the Firebase classes stay behind those interfaces in `data/`. Moving to my own REST backend would mean new `data/` classes and nothing else.

## Setup

You need Flutter 3.50.x (Dart 3.14), Node 22, the Firebase CLI (`npm i -g firebase-tools`), the FlutterFire CLI (`dart pub global activate flutterfire_cli`) and JDK 17.

**1. Firebase project.** Create one and switch it to the Blaze plan (Cloud Functions need it). I set a ₹100 budget alert, and the demo stays far below that. Create Firestore in `asia-south1`. Under Authentication > Sign-in method, enable **Phone** and add `+91 99999 00001` and `+91 99999 00002` as test numbers, both with code `123456`. Then in the repo root run `firebase login` and `firebase use --add`. That writes `.firebaserc`, which is gitignored, so a fresh clone needs this step.

**2. Deploy the backend.**

```
cd functions
npm ci
npm run deploy        # builds, then deploys the 4 functions, rules and indexes
```

Indexes can take a few minutes the first time. Until they're built, My Trips shows a "missing index" error.

**3. Seed drivers.** The scripts use the admin SDK with your own Google login, so run `gcloud auth application-default login` once. Then:

```
npm run seed                 # Ramesh and Suresh, matching the test numbers
npm run seed -- --reset      # same, plus deletes all bookings and tracking docs and frees both drivers
npm run add-driver -- --name "Asha Rao" --phone 9876543210 --vehicle "KA01 MX 4321"
```

The scripts print which project they're writing to before they touch anything. There's no driver signup on purpose, because the brief says only drivers in the database can sign in. A new driver also needs a test number in Auth, or real SMS on a release build.

**4. Run the app.**

```
cd app
flutter pub get
flutterfire configure --project=<your-project-id> --platforms=android \
  --android-package-name=com.devmkunal.driver_booking --out=lib/firebase_options.dart
flutter run
```

Phone sign-in only works once the signing key's SHA-1 and SHA-256 are in the Firebase console. Get them with `cd app/android && ./gradlew signingReport`, add the `debug` ones under Project settings > Your apps, then run `flutterfire configure` again. Without them, sign-in fails with "This build isn't allowed to use phone sign-in yet".

`android/app/build.gradle.kts` sets `compileSdk = 37` because permission_handler needs it. If Gradle can't find the platform, install Android SDK Platform 37.

The steps for a signed release APK are in [docs/release-apk.md](docs/release-apk.md).

## API

Four callables in `asia-south1`, called with `FirebaseFunctions.instanceFor(region: 'asia-south1').httpsCallable(name)`. Errors are standard `HttpsError` codes. More detail in [docs/backend.md](docs/backend.md).

**createBooking** (no auth, guest)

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

Returns `{ bookingId, reference, trackingToken, status, pickupAt, driver }`. `status` is `driver_assigned` with `driver: { name, phone, vehicleNumber }` when someone was free, otherwise `requested` with `driver: null`. Bad input fails with `invalid-argument` and `details.fields` (field name to message), and the form shows each message under its field. `requestId` is a random id per booking attempt. Sending the same one again returns the booking it already made instead of a second one.

**linkDriver** (signed in with phone, no payload). Looks up the token's phone number in `drivers`. If found, it sets a `driverId` custom claim and returns `{ driverId, driver }`. If not, it fails with `permission-denied` and the app signs out.

**updateTripStatus** (driver). Takes `{ bookingId, status }` and returns `{ bookingId, status, changed, nextBookingId }`. Only the next step is allowed. Repeating the current status returns `changed: false`, so a retry after a timeout isn't an error. Someone else's trip is `permission-denied`, and Start is rejected while the driver has another trip on. Every change is added to `statusHistory`.

**pushLocation** (driver). Takes `{ bookingId, lat, lng, accuracy? }`. It's only accepted while the trip is active, otherwise `failed-precondition`, and the app stops sharing when it sees that.

The brief's `GET /track/:token` and `GET /driver/trips` are Firestore reads instead of endpoints: a `get` on `tracking/{token}` and a query on `bookings` where `driverId == me` ordered by `pickupAt`. Both are live streams, so I didn't need polling.

## Data model

| Collection | Fields | Who can read |
| --- | --- | --- |
| `drivers/{id}` | name, phone (E.164), vehicleNumber, isAvailable, freeSince, authUid | that driver |
| `bookings/{id}` | reference, trackingToken, guestName, guestPhone, pickup and drop {lat, lng, label}, pickupAt, status, statusHistory, driverId, timestamps | the assigned driver |
| `bookings/{id}/locations/{auto}` | driverId, lat, lng, accuracy, recordedAt | the assigned driver |
| `tracking/{token}` | bookingId, reference, status, pickup, drop, pickupAt, driver or null, lastLocation or null (cleared on Complete), lastUpdatedAt | anyone with the token, `get` only |

All times are Firestore Timestamps in UTC, and the app shows local time. Firestore has no migrations. The schema lives in the TypeScript types in `functions/src/data/firestore.ts`, `firestore.rules` and `firestore.indexes.json`.

## Decisions I made

**Firebase instead of my own server.** I had two days, and the brief allows a BaaS. Phone auth with test numbers covers the OTP part without an SMS provider, and the functions are still a real backend with the business rules in them. The brief's "backend generates and verifies the OTP" is Firebase Auth doing it here, which the brief says counts.

**A separate tracking doc keyed by the token.** The guest has no account, so knowing the token is the permission. It's 24 random bytes, and the rules allow `get` but not `list`, so nobody can scan for tokens. The doc only holds what the guest should see. The guest's phone number and the location history stay in `bookings`, which a token holder can't read.

**Status rules live in the functions.** The app knows the order too (for the button label), but the function decides. A double tap or an old build can't skip "arrived". The table is in one file, `functions/src/domain/status.ts`, with tests.

**Location.** I used a geolocator position stream plus a 10 s timer that sends the newest fix, but only if it hasn't gone out yet. At first I re-sent the last point every tick, so with no GPS the guest saw "updated 3 s ago" on a frozen marker. I used "while in use" permission with a foreground service notification instead of background location. Updates keep coming with the screen off, and I didn't want the Play Store background-location review for a demo.

**Location permission denied.** The trip can still move, and the driver gets a red banner with Allow / Open settings / Turn on location. Blocking Start felt worse for a driver standing next to the guest.

**No free driver.** The booking stays Requested and the guest sees "waiting for a driver". When a driver completes a trip, they get the oldest waiting booking in the same transaction.

**Retries.** A booking that timed out on the phone but went through on the server used to turn into a second booking when the guest tapped Book again. Now the app keeps one `requestId` per attempt and `createBooking` checks it inside the transaction. A status change the driver retries is a no-op on the server. A quick second tap on the trip button is ignored for a second, so Arrived can't jump straight to Start trip.

The full list of edge cases I went through, and what the app does for each, is in [docs/edge-cases.md](docs/edge-cases.md).

## Not done / known issues

Not built:

- **Optional extras.** No SOS, organizer view or offline location queue. I did do real-time (Firestore streams instead of polling), and the backend is deployed.
- **Driver matching** is "free longest", not nearest. A driver is busy from assignment until they complete, so a booking for next week blocks them until then. Real time-slot availability was more than two days.
- **Waiting bookings go out oldest-created first**, not soonest pickup. A booking left over from earlier testing gets picked before the one you just made, so I reset with `npm run seed -- --reset` before a demo.
- **Driver can't decline a trip.** The backend assigns, and the only way out is to complete it. I'd add a Decline button while the trip is still `driver_assigned`: a `declineTrip` callable puts the booking back to `requested`, adds the driver to a `declinedBy` list, frees them and hands it to the next free driver in the same transaction, skipping anyone who declined. Later the auto-assign would become an offer that expires after about 30 s, so a driver who ignores the phone doesn't hold the booking.
- **No cancel for the guest.** There's no Cancelled status, because it isn't in the brief's list.
- **Abuse protection.** `createBooking` is open by design (no guest account). It needs App Check and a rate limit before anything real.
- **Address search.** The map picker is tap-to-pin with an optional label. It opens on the guest's own location if they allow it (Pune otherwise), and a button drops the pin where they are.
- **Tracking tokens never expire.** Location is cleared when the trip completes, but the rest of the doc stays readable.

Known issues:

- **Swiping the app away mid-trip stops sharing** until the driver opens it again. Reopening goes straight to My Trips and sharing restarts by itself, and meanwhile the guest sees the stale warning after 30 s. A proper background service would fix it.
- **Same driver on two devices.** Signing in on a second phone moves the driver there, but the first phone keeps its token for up to an hour, and both can push location. I hit this when the same test number was signed in on the emulator and my phone.
- **Offline with nothing cached**, Firestore never answers instead of failing. The tracking screen and My Trips give up after 10 s with "Can't reach the server" but keep listening, so the data shows up when the network comes back.
- **Guest offline.** After 30 s the tracking screen says the driver may have lost signal, even though it's the guest who is offline.
- **"Updated X s ago"** compares the phone clock to the server clock, so a phone with the wrong time shows the wrong age.
- **`bookingRequests` docs are never cleaned up.** A TTL policy on `createdAt` would handle it.
- I only ran it on Android, never on iOS.

## Tests

App, with unit, bloc and widget tests and no Firebase needed:

```
cd app
flutter test
```

They cover the TripStatus transitions, booking form validation, BookingBloc, MapPickerBloc (opening on the phone's location, the my-location button), DriverAuthBloc, DriverTripsBloc (trip actions, the double tap guard, the offline timeout), LocationSharingBloc (starts on an active trip, stops on Complete and on `failed-precondition`, permission problems, never re-sends an old fix), TrackingBloc (stale check with a fake clock), the token parsing, the driver action button, My Trips back handling and the map tile error banner.

Backend:

```
cd functions
npm test                 # status table, busy rule and validation, no emulator needed
npm run test:emulator    # also runs the callables against the Firestore + Auth emulators
```

The emulator tests run the real callables. They check that `createBooking` assigns a free driver and marks them busy, that a booking waits when nobody is free, that a retried request id gives back the same booking, that invalid jumps and other drivers are rejected, that location stops being accepted (and is cleared) after Complete, that completing hands over the oldest waiting booking, and that only registered numbers get through `linkDriver`. `test:emulator` needs Java and uses a `demo-` project id, so it never touches the real project.

## With more time I'd

- Match drivers by distance to the pickup and stop the busy rule from blocking drivers for future bookings.
- Add App Check and a rate limit on `createBooking`.
- Run location as a real background service with an offline queue, so a killed app or a tunnel doesn't leave gaps.
- Write widget tests for the tracking screen states, and one integration test for the full flow against the emulators.
