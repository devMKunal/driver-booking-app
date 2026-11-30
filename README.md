# Driver Booking & Live Tracking

A guest books a driver, the backend assigns a free one, the driver signs in with an OTP and runs the trip while the app sends GPS every 10 s, and the guest watches the car move on a map. This is my take-home for the Flutter developer role: one Android Flutter app (guest side and driver side) and a Firebase backend (Auth, Firestore, Cloud Functions in TypeScript).

## Demo

- Video: `<VIDEO LINK>`
- APK: `<APK LINK>`

Demo drivers (Firebase Auth test numbers, so no SMS is sent and the code is always the same):

| Driver | Phone | OTP | Vehicle |
| --- | --- | --- | --- |
| Ramesh Kumar | +91 99999 00001 | 123456 | MH12AB1234 |
| Suresh Patil | +91 99999 00002 | 123456 | MH14CD5678 |

On the sign-in screen you type just `9999900001`. Any number that isn't in the `drivers` collection gets "This number isn't registered as a driver" and is signed out again.

The guest side needs no account. Book from the start screen, and the app takes you to the tracking screen. The reference (like `DRV-7KQ2MX`) and the tracking token are shown there with Copy and Share buttons.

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

The flow from the brief, end to end:

1. Guest fills the form and picks pickup and drop on the map. `createBooking` validates it, picks a free driver inside a transaction, marks them busy and writes a `tracking/{token}` doc.
2. Driver signs in with phone + OTP. `linkDriver` checks the number against `drivers` and puts a `driverId` claim on the token. My Trips is a live query on bookings with that driverId.
3. Driver taps Start. `updateTripStatus` moves the trip to `on_the_way`, and the app starts sending GPS through `pushLocation` every 10 s with a foreground notification.
4. The guest's tracking screen streams the tracking doc, so the status, the driver marker and "updated X s ago" change by themselves.
5. Arrived, Start trip, Complete. On Complete sharing stops, the driver is free again (or gets the oldest waiting booking straight away), and the guest sees the trip as completed.

Statuses: `requested` → `driver_assigned` → `on_the_way` → `arrived_at_pickup` → `trip_started` → `completed`.

## Repo layout

```
app/                    Flutter app (Android)
functions/              Cloud Functions, seed and add-driver scripts, backend tests
firestore.rules
firestore.indexes.json
firebase.json           functions, rules, emulators
docs/backend.md         longer notes on the callables and the busy rule
```

The app is split by feature, each with `data/`, `domain/` and `presentation/{bloc,screens,widgets}`:

```
app/lib/
  app/        router (go_router), DI (get_it), theme, driver_session.dart
  core/       Place, TripStatus, Result, failures, formatting, loading/empty/error widgets
  features/
    role_select/       start screen
    booking/           form, map picker, BookingBloc, createBooking repository
    tracking/          token entry, live map, TrackingBloc
    driver_auth/       phone + OTP, DriverAuthBloc, linkDriver
    driver_trips/      My Trips, trip detail, the big action button, DriverTripsBloc
    location_sharing/  geolocator source, pushLocation repository, LocationSharingBloc, chip and banner
```

Screens only talk to blocs, blocs only know domain models and repository interfaces, and the Firebase classes sit behind those interfaces in `data/`. Swapping Firebase for my own REST backend would mean new `data/` classes and nothing else.

## Setup

You need Flutter 3.50.x (Dart 3.14), Node 22, the Firebase CLI (`npm i -g firebase-tools`), the FlutterFire CLI (`dart pub global activate flutterfire_cli`) and a JDK 17 for the Android build.

### 1. Firebase project

1. Create a project in the Firebase console and switch it to the **Blaze** plan (Cloud Functions need it). I set a ₹100 budget alert, the demo stays far below that.
2. Firestore: create the database in `asia-south1`.
3. Authentication > Sign-in method > **Phone**: enable it. Under "Phone numbers for testing" add `+91 99999 00001` and `+91 99999 00002`, both with code `123456`.
4. In the repo root: `firebase login`, then `firebase use --add` and pick the project. This writes `.firebaserc`, which is gitignored, so every fresh clone needs this step.

### 2. Deploy the backend

```
cd functions
npm ci
npm run deploy        # builds, then deploys the 4 functions, rules and indexes
```

The first deploy of Firestore indexes can take a few minutes. My Trips shows a "missing index" error until the index finishes building.

### 3. Seed drivers

The scripts use the admin SDK with your own Google credentials, so log in once:

```
gcloud auth application-default login
```

Then:

```
npm run seed                 # Ramesh and Suresh, matching the test numbers
npm run seed -- --reset      # same, plus deletes all bookings and tracking docs and frees both drivers
```

Both scripts pick the project from `--project <id>`, then `GCLOUD_PROJECT`, then `.firebaserc`, and print which project they're writing to before doing anything.

### Adding a driver

There's no driver signup on purpose, the brief says only drivers in the database can sign in. To add one:

```
npm run add-driver -- --name "Asha Rao" --phone 9876543210 --vehicle "KA01 MX 4321"
```

It refuses a phone number that's already taken, and if a booking is waiting for a driver, the new one gets it straight away. To sign in with that number you either need real SMS (works on a release build with the SHA keys added) or another test number in Auth.

You can also add a driver by hand in the Firestore console: a doc in `drivers` with `name`, `phone` in E.164 (`+919876543210`), `vehicleNumber`, `isAvailable: true` and `freeSince` set to now. The script is safer because it normalises the phone number and checks for duplicates.

### 4. Run the app

```
cd app
flutter pub get
flutterfire configure --project=<your-project-id> --platforms=android \
  --android-package-name=com.devmkunal.driver_booking --out=lib/firebase_options.dart
```

That writes `lib/firebase_options.dart` and `android/app/google-services.json` and adds the google-services Gradle plugin. Then add your debug SHA keys (below) and `flutter run`.

Note on `compileSdk`: permission_handler needs a newer Android SDK than the Flutter template default, so `android/app/build.gradle.kts` sets `compileSdk = 37`. If Gradle complains about a missing platform, install Android SDK Platform 37 from the SDK Manager.

### SHA keys (phone sign-in fails without them)

Firebase only lets an app use phone auth if the SHA-1 and SHA-256 of the key that signed it are registered. Get them with:

```
cd app/android
./gradlew signingReport
```

Copy the SHA1 and SHA-256 lines for the `debug` variant (and `release`, see below) into Firebase console > Project settings > Your apps > Android app > Add fingerprint. Then run `flutterfire configure` again, or download `google-services.json` again, so the app has the updated config. Without this, sign-in fails with "This build isn't allowed to use phone sign-in yet".

## Release APK

For the demo APK I sign the release build with a proper upload key.

1. Create a keystore once, outside the repo:
   ```
   keytool -genkey -v -keystore ~/driver-booking-upload.jks -keyalg RSA -keysize 2048 -validity 10000 -alias upload
   ```
2. Create `app/android/key.properties` (it's in `android/.gitignore`, never commit it):
   ```
   storePassword=<the password you chose>
   keyPassword=<the password you chose>
   keyAlias=upload
   storeFile=/home/<you>/driver-booking-upload.jks
   ```
3. In `app/android/app/build.gradle.kts`, load it and use it for release. Add above the `android {` block:
   ```kotlin
   import java.util.Properties
   import java.io.FileInputStream

   val keystoreProperties = Properties()
   val keystorePropertiesFile = rootProject.file("key.properties")
   if (keystorePropertiesFile.exists()) {
       keystoreProperties.load(FileInputStream(keystorePropertiesFile))
   }
   ```
   Inside `android { }`, add a signing config and point the release build type at it (replacing the `signingConfigs.getByName("debug")` line the template puts there):
   ```kotlin
   signingConfigs {
       create("release") {
           keyAlias = keystoreProperties["keyAlias"] as String?
           keyPassword = keystoreProperties["keyPassword"] as String?
           storeFile = keystoreProperties["storeFile"]?.let { file(it) }
           storePassword = keystoreProperties["storePassword"] as String?
       }
   }
   buildTypes {
       release {
           signingConfig = signingConfigs.getByName("release")
       }
   }
   ```
   (The `import` lines go at the very top of the file, above `plugins {`.)
4. Register the release SHA keys:
   ```
   keytool -list -v -keystore ~/driver-booking-upload.jks -alias upload
   ```
   Add the SHA1 and SHA-256 to the same Android app in the Firebase console, then refresh `google-services.json` with `flutterfire configure` (same command as above).
5. Build:
   ```
   cd app
   flutter build apk --release
   ```
   The APK is at `app/build/app/outputs/flutter-apk/app-release.apk`. I check it on a phone that never had the app: install, sign in as 99999 00001 / 123456, book from another device, run the trip.

If I'm short on time, the fallback is to leave the template's debug signing on the release build. The debug SHA is already registered, so OTP works, but it's not how I'd ship anything.

## API

Four callables, all in `asia-south1`, called with `FirebaseFunctions.instanceFor(region: 'asia-south1').httpsCallable(name)`. Errors come back as standard `HttpsError` codes. More detail in `docs/backend.md`.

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

`requestId` is a random id the app makes per booking attempt. If a call with the same id already made a booking, you get that booking back instead of a new one. Optional, so old builds still work.

Returns `{ bookingId, reference, trackingToken, status, pickupAt, driver }`. `status` is `driver_assigned` with `driver: { name, phone, vehicleNumber }` when someone was free, otherwise `requested` with `driver: null`. Bad input fails with `invalid-argument` and `details.fields` (field name to message), and the form shows each one under its field. `pickupAt` is epoch millis.

**linkDriver** (signed in with phone, no payload)

Looks up the token's phone number in `drivers`. Found: saves `authUid`, sets a `driverId` custom claim, returns `{ driverId, driver }`. Not found: `permission-denied`, and the app signs out. The app calls `getIdToken(true)` afterwards so the claim is there before the My Trips query runs.

**updateTripStatus** (driver)

`{ bookingId, status }`, where status is `on_the_way`, `arrived_at_pickup`, `trip_started` or `completed`. Returns `{ bookingId, status, changed, nextBookingId }`.

- Only the next step is allowed, anything else is `failed-precondition`. Sending the status the trip already has returns `changed: false`, so a retry after a timeout isn't an error.
- Someone else's trip is `permission-denied`.
- `on_the_way` is rejected if the driver already has another active trip.
- Each change is appended to `statusHistory` and copied to the tracking doc.
- On `completed`, the oldest `requested` booking goes to this driver in the same transaction (`nextBookingId`), or the driver is marked free.

**pushLocation** (driver)

`{ bookingId, lat, lng, accuracy? }`. Accepted only while the trip is `on_the_way`, `arrived_at_pickup` or `trip_started`, otherwise `failed-precondition` (the app stops sharing when it sees that). Adds a point to `bookings/{id}/locations` and updates `lastLocation` and `lastUpdatedAt` on the tracking doc.

What the brief calls `GET /track/:token` and `GET /driver/trips` are Firestore reads instead of endpoints: a `get` on `tracking/{token}` and a query on `bookings` where `driverId == me` ordered by `pickupAt`. Both are live streams.

## Data model

All times are Firestore Timestamps (UTC). The app shows them in local time.

| Collection | Fields | Who can read |
| --- | --- | --- |
| `drivers/{id}` | name, phone (E.164), vehicleNumber, isAvailable, freeSince, authUid, createdAt, updatedAt | that driver |
| `bookings/{id}` | reference, trackingToken, guestName, guestPhone, pickup {lat, lng, label}, drop {lat, lng, label}, pickupAt, status, statusHistory [{status, at}], driverId, createdAt, updatedAt, completedAt | the assigned driver |
| `bookings/{id}/locations/{auto}` | driverId, lat, lng, accuracy, recordedAt | the assigned driver |
| `tracking/{token}` | bookingId, reference, status, pickup, drop, pickupAt, driver {name, phone, vehicleNumber} or null, lastLocation {lat, lng} or null, lastUpdatedAt, updatedAt | anyone with the token, `get` only |

Nobody can write from a client (`firestore.rules`). The functions use the admin SDK. The My Trips query has a composite index on `driverId` + `pickupAt` in `firestore.indexes.json`.

## Decisions I made

**Firebase instead of my own server.** Two days, and the brief allows a BaaS. Phone auth with test numbers covers the OTP part without an SMS provider, Firestore streams give me real-time tracking for free (the brief says polling is fine, but a stream was less code than a polling timer), and the functions are still a real backend with the business rules in them. The PDF's "backend generates and verifies the OTP" is Firebase Auth doing it here.

**A separate tracking doc keyed by the token.** The guest has no account, so knowing the token is the permission. The token is 24 random bytes (32 url-safe chars), and the rules allow `get` but not `list`, so you can't scan the collection for tokens. The doc only has what the guest should see. The guest's view never touches `bookings`, which keeps the guest phone number and the location history away from anyone holding a token.

**Status rules live in the functions.** The app also knows the order (to pick the button label), but the function is what decides. A double tap or an old app build can't skip "arrived", and the table sits in one file (`functions/src/domain/status.ts`) with tests.

**Everything that writes goes through a callable.** Easier to reason about, one place for validation, and the rules stay tiny.

The gaps I found when I read the brief closely, and what I did about each:

| Gap | What I did |
| --- | --- |
| How do drivers sign up? | They don't. Seeded, plus `npm run add-driver`. Unknown numbers are rejected by `linkDriver` |
| Availability for scheduled bookings | A driver is busy from assignment until they complete. Simple, and I know it's wrong for bookings days ahead (see below) |
| Two active trips for one driver | Follows from the busy rule. The backend still rejects Start if another trip is active |
| No driver free | Booking stays Requested, guest sees "waiting for a driver". On Complete, the freed driver gets the oldest waiting booking in the same transaction |
| App killed mid-trip | Sharing follows the active trip in the My Trips stream, and the app opens straight to My Trips if a driver is signed in. So reopening the app restarts sharing with no extra code |
| Location permission denied | I let the trip move and show a red banner with Allow / Open settings / Turn on location. Blocking Start felt worse for a driver standing next to the guest. Coming back to the app retries by itself |
| Logout during a trip | Warning dialog, then sharing stops before sign-out. The trip stays open on the backend |
| Guest loses the token | Copy and Share on the tracking screen, last token saved on the phone, "My last booking" on the start screen |
| Stale location | "Updated X s ago" under the map. After 30 s with no update it turns orange and the marker goes grey |
| Tracking before start / after completion | Before On the way: pickup and drop pins only. Completed: marker hidden, completed card instead of the driver card |
| Booking retried after a timeout | The app keeps one random `requestId` per attempt and sends it again when Book is tapped after a failure. `createBooking` checks it inside the transaction and returns the booking it already made. Double taps and system back are blocked while the call is running |
| Validation | Same rules in the form and in `createBooking`: required fields, 10 digit Indian mobile, both points set and at least 100 m apart, pickup time not in the past (5 min slack) and within 30 days |
| Proof of every status change | `statusHistory` gets `{status, at}` on each change |
| Time zones | Timestamps in UTC everywhere, local time only in the UI |

Location is sent with a geolocator position stream plus a 10 s timer that pushes the latest fix. The timer only sends a fix that hasn't gone out yet. At first it re-sent the last cached point every tick, so with no GPS signal the guest kept seeing "updated 3 s ago" on a frozen marker and the stale warning never showed up. Now no new fix means no push, and the guest's 30 s warning works off the server write time like before. I used "while in use" permission with a foreground service notification instead of background location. Updates keep coming with the screen off, and I didn't want the Play Store background-location review for a demo.

## Not done / known issues

Things I decided not to build:

| Gap | Why not now | What production would need |
| --- | --- | --- |
| Driver self-signup | The brief wants only pre-registered drivers | Admin panel with KYC and document checks |
| Cancel a booking, driver rejects a trip | Not in the brief's status list | A Cancelled status and reassignment |
| Guest phone isn't verified | Brief says no guest account | OTP for the guest at booking time |
| Nearest-driver matching | Brief only asks for an available driver | Geohash query plus ETA ranking |
| Time-slot availability | The busy rule blocks a driver until their trip is done, even for a booking next week | Availability per slot, assignment closer to pickup time |
| Driver online/offline toggle | Not in the brief | A shift toggle that feeds assignment |
| Tracking token expiry | Not in the brief | Expire tracking ~24 h after completion |
| Offline location queue | Optional extra, cut for time | Store points locally, sync in order |
| SOS, organizer view | Optional extras | Alert saved with location; ops dashboard of active trips |
| Abuse protection | Demo scope. `createBooking` is open by design | App Check and rate limits |
| Push notifications on status change | Not in the brief | FCM to guest and driver |
| Address search | Tap-to-pin covers the brief | Geocoding API in the map picker |

Known issues:

- **Editing `isAvailable` by hand.** While testing I flipped a busy driver back to available in the console and they got a second booking. The flag is only a shortcut now: `createBooking` checks that the driver really has no open booking before assigning, skips them if they do and sets the flag back to busy (with a warning in the logs). Completing a trip also won't free a driver who still holds another one. There's an emulator test for both. Editing other fields by hand (status, driverId) can still confuse things, I didn't try to guard against that.
- **Double booking on retry.** Found this while writing the test plan: if `createBooking` timed out on the phone but went through on the server, tapping Book again made a second booking and took the second driver. Fixed with the `requestId` above, there are emulator tests for a plain retry and for two calls racing. It only holds while the form is unchanged, editing any field counts as a new booking. The id also lives in memory only, so killing the app mid-call and booking again can still make a second one. `bookingRequests` docs are never cleaned up, a TTL policy on `createdAt` would handle that.
- **Swiping the app away mid-trip stops sharing** until the driver opens it again. The guest sees the stale warning after 30 s. A proper background service would fix it, I went with resume-on-launch.
- **compileSdk 37.** `android/app/build.gradle.kts` has `compileSdk = 37` because permission_handler needed it. The Flutter template default was lower.
- **Map tiles need internet.** When OSM tiles fail, both maps show a small "Map didn't load" banner with Retry. The pins and the rest of the screen still work, but there's no offline tile cache.
- **Offline with nothing cached**, Firestore doesn't fail, it just never answers. I found this by clearing app data and opening a token with the network off: the loader spun forever. Now the tracking screen and My Trips give up after 10 s with "Can't reach the server" and a retry, but they keep listening, so the data shows up by itself when the network is back. An empty list from the cache is also ignored on My Trips, so a driver offline doesn't see "No trips yet" by mistake.
- The phone clock and the server clock never match exactly, so "updated X s ago" can be off by a second or two. I clamp it at zero so it never says "-2 s".
- Android only. I never ran it on iOS.

## With more time I'd

- Do driver matching by distance from the pickup and stop the busy rule from blocking drivers for future bookings.
- Add App Check and a per-IP rate limit on `createBooking`, since it's open to anyone.
- Run location as a real background service with an offline queue, so a killed app or a tunnel doesn't leave gaps.
- Add widget tests for the tracking screen states and one integration test against the emulators for the full flow.

## Tests

App (unit, bloc and widget tests, no Firebase needed):

```
cd app
flutter test
```

They cover the TripStatus transitions, booking form validation, BookingBloc, DriverAuthBloc, DriverTripsBloc (the trip actions), LocationSharingBloc (starts on an active trip, stops on complete and on `failed-precondition`, permission problems, never re-sends an old fix), TrackingBloc (stale check with a fake clock), the driver action button and the map tiles error banner.

Backend:

```
cd functions
npm test                 # status table, busy rule and validation, no emulator needed
npm run test:emulator    # also runs the callables against the Firestore + Auth emulators
```

The emulator tests cover what I care about most: `createBooking` assigns a free driver and marks them busy, a booking waits when nobody is free, invalid jumps and other drivers are rejected, location stops being accepted after Complete, completing hands the oldest waiting booking to the same driver, Start is rejected while another trip is active, and only registered numbers get through `linkDriver`. `test:emulator` needs Java for the emulators and uses a `demo-` project id, so it never touches the real project.
