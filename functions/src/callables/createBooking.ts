import { Timestamp } from "firebase-admin/firestore";
import { CallableRequest, HttpsError, onCall } from "firebase-functions/v2/https";
import { logger } from "firebase-functions/v2";
import { TripStatus } from "../domain/status";
import { newReference, newTrackingToken } from "../domain/ids";
import { parseRequestId, validateBookingInput } from "../domain/validation";
import { findFreeDriver } from "../data/assignment";
import {
  BookingDoc,
  DriverSnapshot,
  StatusEntry,
  bookingRequestsCol,
  bookingsCol,
  driverSnapshot,
  trackingCol,
} from "../data/firestore";
import { callableOptions } from "./options";

export interface CreateBookingResult {
  bookingId: string;
  reference: string;
  trackingToken: string;
  status: TripStatus;
  pickupAt: number;
  driver: DriverSnapshot | null;
}

type TxOutcome =
  | { replayed: true; result: CreateBookingResult }
  | {
      replayed: false;
      status: TripStatus;
      driver: DriverSnapshot | null;
      driverId: string | null;
      staleDriverIds: string[];
    };

// Guests have no account, so this one is open. App Check and a rate limit
// would go here in production.
export async function createBookingHandler(req: CallableRequest<unknown>): Promise<CreateBookingResult> {
  const parsed = validateBookingInput(req.data);
  const requestId = parseRequestId((req.data as { requestId?: unknown } | null)?.requestId);
  if (!parsed.ok || requestId === null) {
    const fields = parsed.ok ? {} : { ...parsed.errors };
    if (requestId === null) fields.requestId = "Bad request id";
    throw new HttpsError("invalid-argument", "Some booking fields are invalid", { fields });
  }
  const input = parsed.value;

  const bookingRef = bookingsCol.doc();
  const reference = newReference();
  const trackingToken = newTrackingToken();
  const pickupAt = Timestamp.fromDate(input.pickupAt);
  const requestRef = requestId ? bookingRequestsCol.doc(requestId) : null;

  const outcome = await bookingsCol.firestore.runTransaction<TxOutcome>(async (tx) => {
    // A timeout on the phone doesn't mean the booking failed. When the app
    // retries with the same request id, hand back what the first call made.
    // This read is inside the transaction, so two calls racing with the same
    // id can't both get past it.
    if (requestRef) {
      const previous = await tx.get(requestRef);
      if (previous.exists) {
        const prev = previous.data()!;
        if (prev.guestPhone !== input.guestPhone) {
          throw new HttpsError("already-exists", "This request id was already used");
        }
        const tracking = (await tx.get(trackingCol.doc(prev.trackingToken))).data();
        if (!tracking) throw new HttpsError("internal", "Booking for this request is missing");
        return {
          replayed: true,
          result: {
            bookingId: prev.bookingId,
            reference: tracking.reference,
            trackingToken: prev.trackingToken,
            status: tracking.status,
            pickupAt: tracking.pickupAt.toMillis(),
            driver: tracking.driver,
          },
        };
      }
    }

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
    if (requestRef) {
      tx.create(requestRef, { bookingId: bookingRef.id, trackingToken, guestPhone: input.guestPhone, createdAt: now });
    }

    return {
      replayed: false,
      status,
      driver,
      driverId: free?.id ?? null,
      staleDriverIds: stale.map((d) => d.id),
    };
  });

  if (outcome.replayed) {
    logger.info("booking request replayed", { requestId, bookingId: outcome.result.bookingId });
    return outcome.result;
  }

  if (outcome.staleDriverIds.length > 0) {
    logger.warn("drivers flagged available but holding a trip, marked busy", { driverIds: outcome.staleDriverIds });
  }
  logger.info("booking created", {
    bookingId: bookingRef.id,
    reference,
    requestId: requestId ?? null,
    status: outcome.status,
    driverId: outcome.driverId,
  });

  return {
    bookingId: bookingRef.id,
    reference,
    trackingToken,
    status: outcome.status,
    pickupAt: pickupAt.toMillis(),
    driver: outcome.driver,
  };
}

export const createBooking = onCall(callableOptions, createBookingHandler);
