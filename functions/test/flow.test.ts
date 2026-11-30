// Runs against the Firestore and Auth emulators:
//   npm run test:emulator
// Without the emulator env vars these tests are skipped.
import { after, beforeEach, describe, test } from "node:test";
import assert from "node:assert/strict";
import type { CallableRequest } from "firebase-functions/v2/https";

const useEmulator = Boolean(process.env.FIRESTORE_EMULATOR_HOST && process.env.FIREBASE_AUTH_EMULATOR_HOST);

describe("callables against the emulator", { skip: !useEmulator && "emulator not running" }, () => {
  // Imported lazily so the unit tests don't try to initialise firebase-admin.
  const load = async () => {
    const [fs, auth, create, link, update, push, drivers] = await Promise.all([
      import("../src/data/firestore"),
      import("firebase-admin/auth"),
      import("../src/callables/createBooking"),
      import("../src/callables/linkDriver"),
      import("../src/callables/updateTripStatus"),
      import("../src/callables/pushLocation"),
      import("../scripts/drivers"),
    ]);
    return { ...fs, getAuth: auth.getAuth, ...create, ...link, ...update, ...push, ...drivers };
  };
  let m: Awaited<ReturnType<typeof load>>;

  const asDriver = (driverId: string, data: unknown) =>
    ({ data, auth: { uid: `uid_${driverId}`, token: { driverId } } }) as unknown as CallableRequest<unknown>;
  const asGuest = (data: unknown) => ({ data }) as unknown as CallableRequest<unknown>;

  let bookingSeq = 0;
  const bookingInput = () => ({
    guestName: `Guest ${++bookingSeq}`,
    guestPhone: "9876543210",
    pickup: { lat: 18.5204, lng: 73.8567, label: "Pune Station" },
    drop: { lat: 18.5793, lng: 73.9089, label: "Pune Airport" },
    pickupAt: Date.now() + 60 * 60 * 1000,
  });

  async function addDriver(id: string, phone: string) {
    await m.createDriver({ id, name: `Driver ${id}`, phone, vehicleNumber: "MH12AB1234" });
  }

  async function driverOf(id: string) {
    return (await m.driversCol.doc(id).get()).data()!;
  }

  async function bookingOf(id: string) {
    return (await m.bookingsCol.doc(id).get()).data()!;
  }

  async function moveTo(driverId: string, bookingId: string, ...statuses: string[]) {
    for (const status of statuses) await m.updateTripStatusHandler(asDriver(driverId, { bookingId, status }));
  }

  async function expectCode(p: Promise<unknown>, code: string) {
    await assert.rejects(p, (err: { code?: string }) => {
      assert.equal(err.code, code);
      return true;
    });
  }

  beforeEach(async () => {
    m ??= await load();
    const project = process.env.GCLOUD_PROJECT;
    await fetch(
      `http://${process.env.FIRESTORE_EMULATOR_HOST}/emulator/v1/projects/${project}/databases/(default)/documents`,
      { method: "DELETE" },
    );
  });

  after(async () => {
    await m?.db.terminate();
  });

  test("createBooking assigns a free driver and marks them busy", async () => {
    await addDriver("d1", "+919999900001");
    const res = await m.createBookingHandler(asGuest(bookingInput()));

    assert.equal(res.status, "driver_assigned");
    assert.match(res.reference, /^DRV-[A-Z0-9]{6}$/);
    assert.ok(res.trackingToken.length >= 24);
    assert.equal(res.driver?.phone, "+919999900001");
    assert.equal((await driverOf("d1")).isAvailable, false);

    const booking = await bookingOf(res.bookingId);
    assert.equal(booking.driverId, "d1");
    assert.equal(booking.guestPhone, "+919876543210");
    assert.deepEqual(booking.statusHistory.map((h) => h.status), ["requested", "driver_assigned"]);

    const tracking = (await m.trackingCol.doc(res.trackingToken).get()).data()!;
    assert.equal(tracking.bookingId, res.bookingId);
    assert.equal(tracking.driver?.name, "Driver d1");
  });

  test("booking stays requested when every driver is busy", async () => {
    await addDriver("d1", "+919999900001");
    await m.createBookingHandler(asGuest(bookingInput()));
    const second = await m.createBookingHandler(asGuest(bookingInput()));

    assert.equal(second.status, "requested");
    assert.equal(second.driver, null);
    assert.equal((await bookingOf(second.bookingId)).driverId, null);
  });

  test("createBooking rejects bad input with field errors", async () => {
    await assert.rejects(m.createBookingHandler(asGuest({ ...bookingInput(), guestPhone: "123" })), (err: any) => {
      assert.equal(err.code, "invalid-argument");
      assert.ok(err.details.fields.guestPhone);
      return true;
    });
  });

  test("a retry with the same request id gets the first booking back, not a second one", async () => {
    await addDriver("d1", "+919999900001");
    await addDriver("d2", "+919999900002");
    const input = { ...bookingInput(), requestId: "retry_req_0123456789ab" };

    const first = await m.createBookingHandler(asGuest(input));
    const retry = await m.createBookingHandler(asGuest(input));

    assert.equal(retry.bookingId, first.bookingId);
    assert.equal(retry.trackingToken, first.trackingToken);
    assert.equal(retry.reference, first.reference);
    assert.deepEqual(retry.driver, first.driver);
    assert.equal((await m.bookingsCol.get()).size, 1);
    const other = first.driver?.phone === "+919999900001" ? "d2" : "d1";
    assert.equal((await driverOf(other)).isAvailable, true);
  });

  test("two calls racing with the same request id still make one booking", async () => {
    await addDriver("d1", "+919999900001");
    await addDriver("d2", "+919999900002");
    const input = { ...bookingInput(), requestId: "race_req_0123456789abc" };

    const [a, b] = await Promise.all([
      m.createBookingHandler(asGuest(input)),
      m.createBookingHandler(asGuest(input)),
    ]);

    assert.equal(a.bookingId, b.bookingId);
    assert.equal((await m.bookingsCol.get()).size, 1);
  });

  test("a replay returns the booking's current status", async () => {
    await addDriver("d1", "+919999900001");
    const input = { ...bookingInput(), requestId: "status_req_0123456789a" };
    const first = await m.createBookingHandler(asGuest(input));
    await moveTo("d1", first.bookingId, "on_the_way");

    const retry = await m.createBookingHandler(asGuest(input));
    assert.equal(retry.status, "on_the_way");
  });

  test("different request ids are different bookings", async () => {
    await addDriver("d1", "+919999900001");
    await addDriver("d2", "+919999900002");
    const a = await m.createBookingHandler(asGuest({ ...bookingInput(), requestId: "first_req_0123456789ab" }));
    const b = await m.createBookingHandler(asGuest({ ...bookingInput(), requestId: "other_req_0123456789ab" }));
    assert.notEqual(a.bookingId, b.bookingId);
  });

  test("a request id can't be reused to read someone else's booking", async () => {
    await addDriver("d1", "+919999900001");
    const requestId = "steal_req_0123456789ab";
    await m.createBookingHandler(asGuest({ ...bookingInput(), requestId }));
    await expectCode(
      m.createBookingHandler(asGuest({ ...bookingInput(), guestPhone: "9123456789", requestId })),
      "already-exists",
    );
  });

  test("a malformed request id is a field error", async () => {
    await assert.rejects(m.createBookingHandler(asGuest({ ...bookingInput(), requestId: "abc" })), (err: any) => {
      assert.equal(err.code, "invalid-argument");
      assert.ok(err.details.fields.requestId);
      return true;
    });
  });

  test("driver moves the trip through every status and location stops after complete", async () => {
    await addDriver("d1", "+919999900001");
    const { bookingId, trackingToken } = await m.createBookingHandler(asGuest(bookingInput()));
    const push = () => m.pushLocationHandler(asDriver("d1", { bookingId, lat: 18.53, lng: 73.86, accuracy: 5 }));

    await expectCode(push(), "failed-precondition");

    await moveTo("d1", bookingId, "on_the_way");
    await push();
    let tracking = (await m.trackingCol.doc(trackingToken).get()).data()!;
    assert.equal(tracking.status, "on_the_way");
    assert.deepEqual(tracking.lastLocation, { lat: 18.53, lng: 73.86 });
    assert.ok(tracking.lastUpdatedAt);

    await moveTo("d1", bookingId, "arrived_at_pickup", "trip_started", "completed");
    await expectCode(push(), "failed-precondition");

    const booking = await bookingOf(bookingId);
    assert.deepEqual(booking.statusHistory.map((h) => h.status), [
      "requested",
      "driver_assigned",
      "on_the_way",
      "arrived_at_pickup",
      "trip_started",
      "completed",
    ]);
    tracking = (await m.trackingCol.doc(trackingToken).get()).data()!;
    assert.equal(tracking.status, "completed");
    assert.equal(tracking.lastLocation, null);
    assert.equal((await m.locationsCol(bookingId).get()).size, 1);
    assert.equal((await driverOf("d1")).isAvailable, true);
  });

  test("status can't skip a step, and a repeat of the same step is a no-op", async () => {
    await addDriver("d1", "+919999900001");
    const { bookingId } = await m.createBookingHandler(asGuest(bookingInput()));

    await expectCode(m.updateTripStatusHandler(asDriver("d1", { bookingId, status: "arrived_at_pickup" })), "failed-precondition");
    await expectCode(m.updateTripStatusHandler(asDriver("d1", { bookingId, status: "requested" })), "invalid-argument");

    await moveTo("d1", bookingId, "on_the_way");
    const again = await m.updateTripStatusHandler(asDriver("d1", { bookingId, status: "on_the_way" }));
    assert.equal(again.changed, false);
    assert.equal((await bookingOf(bookingId)).statusHistory.length, 3);
  });

  test("another driver can't touch the trip", async () => {
    await addDriver("d1", "+919999900001");
    await addDriver("d2", "+919999900002");
    const { bookingId } = await m.createBookingHandler(asGuest(bookingInput()));
    const owner = (await bookingOf(bookingId)).driverId!;
    const other = owner === "d1" ? "d2" : "d1";

    await expectCode(m.updateTripStatusHandler(asDriver(other, { bookingId, status: "on_the_way" })), "permission-denied");
    await expectCode(m.pushLocationHandler(asDriver(other, { bookingId, lat: 1, lng: 1 })), "permission-denied");
  });

  test("completing a trip hands the oldest waiting booking to the same driver", async () => {
    await addDriver("d1", "+919999900001");
    const first = await m.createBookingHandler(asGuest(bookingInput()));
    const waitingOld = await m.createBookingHandler(asGuest(bookingInput()));
    const waitingNew = await m.createBookingHandler(asGuest(bookingInput()));
    assert.equal(waitingOld.status, "requested");

    await moveTo("d1", first.bookingId, "on_the_way", "arrived_at_pickup", "trip_started");
    const done = await m.updateTripStatusHandler(asDriver("d1", { bookingId: first.bookingId, status: "completed" }));

    assert.equal(done.nextBookingId, waitingOld.bookingId);
    const reassigned = await bookingOf(waitingOld.bookingId);
    assert.equal(reassigned.status, "driver_assigned");
    assert.equal(reassigned.driverId, "d1");
    const tracking = (await m.trackingCol.doc(waitingOld.trackingToken).get()).data()!;
    assert.equal(tracking.driver?.phone, "+919999900001");
    assert.equal((await bookingOf(waitingNew.bookingId)).status, "requested");
    assert.equal((await driverOf("d1")).isAvailable, false);
  });

  test("start is rejected while the driver has another active trip", async () => {
    await addDriver("d1", "+919999900001");
    const a = await m.createBookingHandler(asGuest(bookingInput()));
    await moveTo("d1", a.bookingId, "on_the_way");

    // The busy rule never gives d1 a second trip, so fake one like a manual console edit would.
    const b = await m.createBookingHandler(asGuest(bookingInput()));
    await m.bookingsCol.doc(b.bookingId).update({ driverId: "d1", status: "driver_assigned" });

    await expectCode(m.updateTripStatusHandler(asDriver("d1", { bookingId: b.bookingId, status: "on_the_way" })), "failed-precondition");
  });

  test("a new driver picks up a waiting booking right away", async () => {
    await addDriver("d1", "+919999900001");
    await m.createBookingHandler(asGuest(bookingInput()));
    const waiting = await m.createBookingHandler(asGuest(bookingInput()));

    await addDriver("d2", "+919999900002");
    assert.equal((await bookingOf(waiting.bookingId)).driverId, "d2");
    assert.equal((await driverOf("d2")).isAvailable, false);
  });

  test("a driver flagged available by hand but holding a trip is skipped and marked busy again", async () => {
    // Dev's case: Suresh has an open trip, someone flips isAvailable back to
    // true in the console. His freeSince is older than Ramesh's, so the old
    // pick (first available by freeSince) chose him again.
    await addDriver("suresh", "+919999900002");
    const first = await m.createBookingHandler(asGuest(bookingInput()));
    assert.equal(first.driver?.phone, "+919999900002");
    await addDriver("ramesh", "+919999900001");
    await m.driversCol.doc("suresh").update({ isAvailable: true });

    const second = await m.createBookingHandler(asGuest(bookingInput()));

    assert.equal(second.driver?.phone, "+919999900001");
    assert.equal((await bookingOf(second.bookingId)).driverId, "ramesh");
    assert.equal((await driverOf("suresh")).isAvailable, false);
    assert.equal((await driverOf("ramesh")).isAvailable, false);
  });

  test("booking waits instead of going to a stale driver when nobody is really free", async () => {
    await addDriver("d1", "+919999900001");
    await m.createBookingHandler(asGuest(bookingInput()));
    await m.driversCol.doc("d1").update({ isAvailable: true });

    const second = await m.createBookingHandler(asGuest(bookingInput()));
    assert.equal(second.status, "requested");
    assert.equal((await driverOf("d1")).isAvailable, false);
  });

  test("completing one trip doesn't free a driver who still holds another", async () => {
    await addDriver("d1", "+919999900001");
    const a = await m.createBookingHandler(asGuest(bookingInput()));
    const b = await m.createBookingHandler(asGuest(bookingInput()));
    await m.bookingsCol.doc(b.bookingId).update({ driverId: "d1", status: "driver_assigned" });
    const waiting = await m.createBookingHandler(asGuest(bookingInput()));

    await moveTo("d1", a.bookingId, "on_the_way", "arrived_at_pickup", "trip_started");
    const done = await m.updateTripStatusHandler(asDriver("d1", { bookingId: a.bookingId, status: "completed" }));

    assert.equal(done.nextBookingId, null);
    assert.equal((await driverOf("d1")).isAvailable, false);
    assert.equal((await bookingOf(waiting.bookingId)).status, "requested");
  });

  test("linkDriver only lets registered numbers in", async () => {
    await addDriver("d1", "+919999900001");
    const uid = `link_${Date.now()}`;
    await m.getAuth().createUser({ uid, phoneNumber: "+919999900001" });

    const req = (phone: string) => ({ data: {}, auth: { uid, token: { phone_number: phone } } }) as unknown as CallableRequest<unknown>;

    await expectCode(m.linkDriverHandler(req("+918888800000")), "permission-denied");

    const res = await m.linkDriverHandler(req("+919999900001"));
    assert.equal(res.driverId, "d1");
    assert.equal((await driverOf("d1")).authUid, uid);
    assert.equal((await m.getAuth().getUser(uid)).customClaims?.driverId, "d1");

    await m.getAuth().deleteUser(uid);
  });
});
