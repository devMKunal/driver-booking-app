import { Timestamp } from "firebase-admin/firestore";
import { CallableRequest, HttpsError, onCall } from "firebase-functions/v2/https";
import { logger } from "firebase-functions/v2";
import { ACTIVE_STATUSES, DRIVER_SETTABLE, TripStatus, canTransition, isTripStatus } from "../domain/status";
import { assignWaitingBooking, findOldestWaiting, hasOpenTrip } from "../data/assignment";
import { requireDriver, requireString } from "../data/auth";
import { bookingsCol, driversCol, trackingCol } from "../data/firestore";
import { callableOptions } from "./options";

export interface UpdateTripStatusResult {
  bookingId: string;
  status: TripStatus;
  changed: boolean;
  // Set when completing this trip handed the driver a waiting booking.
  nextBookingId: string | null;
}

export async function updateTripStatusHandler(req: CallableRequest<unknown>): Promise<UpdateTripStatusResult> {
  const driverId = await requireDriver(req);
  const data = (req.data ?? {}) as Record<string, unknown>;
  const bookingId = requireString(data.bookingId, "bookingId");
  const next = data.status;
  if (!isTripStatus(next) || !DRIVER_SETTABLE.includes(next)) {
    throw new HttpsError("invalid-argument", "Unknown status");
  }

  const result = await bookingsCol.firestore.runTransaction(async (tx) => {
    const bookingRef = bookingsCol.doc(bookingId);
    const snap = await tx.get(bookingRef);
    if (!snap.exists) throw new HttpsError("not-found", "Trip not found");
    const booking = snap.data()!;

    if (booking.driverId !== driverId) {
      throw new HttpsError("permission-denied", "This trip isn't assigned to you");
    }

    // A retried request (flaky network, double tap) lands here. Treat it as
    // success instead of showing the driver an error for something that worked.
    if (booking.status === next) {
      return { bookingId, status: next, changed: false, nextBookingId: null };
    }

    if (!canTransition(booking.status, next)) {
      throw new HttpsError("failed-precondition", `Can't move a trip from ${booking.status} to ${next}`);
    }

    if (next === "on_the_way") {
      // The busy rule should already make this impossible. It's a safety net
      // in case data was edited by hand in the console.
      const active = await tx.get(
        bookingsCol.where("driverId", "==", driverId).where("status", "in", [...ACTIVE_STATUSES]),
      );
      if (active.docs.some((d) => d.id !== bookingId)) {
        throw new HttpsError("failed-precondition", "Finish your current trip before starting another one");
      }
    }

    const driverRef = driversCol.doc(driverId);
    const completing = next === "completed";
    // Should never be true, but if the driver somehow holds a second trip,
    // freeing them here would let createBooking stack a third one on top.
    const stillHolding = completing ? await hasOpenTrip(tx, driverId, bookingId) : false;
    const waiting = completing && !stillHolding ? await findOldestWaiting(tx) : null;
    const driverSnap = completing && !stillHolding ? await tx.get(driverRef) : null;

    const now = Timestamp.now();
    tx.update(bookingRef, {
      status: next,
      statusHistory: [...booking.statusHistory, { status: next, at: now }],
      updatedAt: now,
      ...(next === "completed" ? { completedAt: now } : {}),
    });
    // The token never expires, so once the trip is over it shouldn't keep
    // showing where the driver was.
    tx.update(trackingCol.doc(booking.trackingToken), {
      status: next,
      updatedAt: now,
      ...(completing ? { lastLocation: null } : {}),
    });

    let nextBookingId: string | null = null;
    if (completing && !stillHolding) {
      if (waiting && driverSnap?.exists) {
        assignWaitingBooking(tx, waiting, driverId, driverSnap.data()!, now);
        nextBookingId = waiting.id;
      } else {
        tx.update(driverRef, { isAvailable: true, freeSince: now, updatedAt: now });
      }
    }

    return { bookingId, status: next, changed: true, nextBookingId };
  });

  if (result.changed) {
    logger.info("trip status changed", { bookingId, driverId, status: result.status, nextBookingId: result.nextBookingId });
  }
  return result;
}

export const updateTripStatus = onCall(callableOptions, updateTripStatusHandler);
