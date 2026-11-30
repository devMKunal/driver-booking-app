import { Timestamp } from "firebase-admin/firestore";
import { CallableRequest, HttpsError, onCall } from "firebase-functions/v2/https";
import { logger } from "firebase-functions/v2";
import { TripStatus } from "../domain/status";
import { newReference, newTrackingToken } from "../domain/ids";
import { validateBookingInput } from "../domain/validation";
import { findFreeDriver } from "../data/assignment";
import { BookingDoc, DriverSnapshot, StatusEntry, bookingsCol, driverSnapshot, trackingCol } from "../data/firestore";
import { callableOptions } from "./options";

export interface CreateBookingResult {
  bookingId: string;
  reference: string;
  trackingToken: string;
  status: TripStatus;
  pickupAt: number;
  driver: DriverSnapshot | null;
}

// Guests have no account, so this one is open. App Check and a rate limit
// would go here in production.
export async function createBookingHandler(req: CallableRequest<unknown>): Promise<CreateBookingResult> {
  const parsed = validateBookingInput(req.data);
  if (!parsed.ok) {
    throw new HttpsError("invalid-argument", "Some booking fields are invalid", { fields: parsed.errors });
  }
  const input = parsed.value;

  const bookingRef = bookingsCol.doc();
  const reference = newReference();
  const trackingToken = newTrackingToken();
  const pickupAt = Timestamp.fromDate(input.pickupAt);

  const result = await bookingsCol.firestore.runTransaction(async (tx) => {
    const { driver: free, stale } = await findFreeDriver(tx);
    const now = Timestamp.now();
    for (const doc of stale) tx.update(doc.ref, { isAvailable: false, updatedAt: now });

    const history: StatusEntry[] = [{ status: "requested", at: now }];
    let status: TripStatus = "requested";
    let driver: DriverSnapshot | null = null;

    if (free) {
      status = "driver_assigned";
      history.push({ status, at: now });
      driver = driverSnapshot(free.data());
      tx.update(free.ref, { isAvailable: false, updatedAt: now });
    }

    const booking: BookingDoc = {
      reference,
      trackingToken,
      guestName: input.guestName,
      guestPhone: input.guestPhone,
      pickup: input.pickup,
      drop: input.drop,
      pickupAt,
      status,
      statusHistory: history,
      driverId: free ? free.id : null,
      createdAt: now,
      updatedAt: now,
    };
    tx.create(bookingRef, booking);
    tx.create(trackingCol.doc(trackingToken), {
      bookingId: bookingRef.id,
      reference,
      status,
      pickup: input.pickup,
      drop: input.drop,
      pickupAt,
      driver,
      lastLocation: null,
      lastUpdatedAt: null,
      updatedAt: now,
    });

    return { status, driver, driverId: free?.id ?? null, staleDriverIds: stale.map((d) => d.id) };
  });

  if (result.staleDriverIds.length > 0) {
    logger.warn("drivers flagged available but holding a trip, marked busy", { driverIds: result.staleDriverIds });
  }
  logger.info("booking created", { bookingId: bookingRef.id, reference, status: result.status, driverId: result.driverId });

  return {
    bookingId: bookingRef.id,
    reference,
    trackingToken,
    status: result.status,
    pickupAt: pickupAt.toMillis(),
    driver: result.driver,
  };
}

export const createBooking = onCall(callableOptions, createBookingHandler);
