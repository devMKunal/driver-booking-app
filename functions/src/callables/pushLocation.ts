import { FieldValue } from "firebase-admin/firestore";
import { CallableRequest, HttpsError, onCall } from "firebase-functions/v2/https";
import { isActive } from "../domain/status";
import { parseCoordinates } from "../domain/validation";
import { requireDriver, requireString } from "../data/auth";
import { bookingsCol, locationsCol, trackingCol } from "../data/firestore";
import { callableOptions } from "./options";

export interface PushLocationResult {
  accepted: true;
}

export async function pushLocationHandler(req: CallableRequest<unknown>): Promise<PushLocationResult> {
  const driverId = await requireDriver(req);
  const data = (req.data ?? {}) as Record<string, unknown>;
  const bookingId = requireString(data.bookingId, "bookingId");
  const coords = parseCoordinates(data);
  if (!coords) throw new HttpsError("invalid-argument", "lat and lng must be valid coordinates");

  // Done in a transaction so a point that races with "Complete" is rejected
  // instead of landing after the trip ended.
  await bookingsCol.firestore.runTransaction(async (tx) => {
    const snap = await tx.get(bookingsCol.doc(bookingId));
    if (!snap.exists) throw new HttpsError("not-found", "Trip not found");
    const booking = snap.data()!;

    if (booking.driverId !== driverId) {
      throw new HttpsError("permission-denied", "This trip isn't assigned to you");
    }
    if (!isActive(booking.status)) {
      throw new HttpsError("failed-precondition", "Location is only accepted while the trip is active");
    }

    const recordedAt = FieldValue.serverTimestamp();
    tx.create(locationsCol(bookingId).doc(), {
      driverId,
      lat: coords.lat,
      lng: coords.lng,
      accuracy: coords.accuracy,
      recordedAt,
    });
    tx.update(trackingCol.doc(booking.trackingToken), {
      lastLocation: { lat: coords.lat, lng: coords.lng },
      lastUpdatedAt: recordedAt,
    });
  });

  return { accepted: true };
}

export const pushLocation = onCall(callableOptions, pushLocationHandler);
