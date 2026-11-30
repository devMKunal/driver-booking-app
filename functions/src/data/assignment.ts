import { QueryDocumentSnapshot, Timestamp, Transaction } from "firebase-admin/firestore";
import { HOLDING_STATUSES } from "../domain/status";
import { BookingDoc, DriverDoc, bookingsCol, driverSnapshot, driversCol, trackingCol } from "./firestore";

// Firestore transactions need every read before the first write, so these
// helpers are split into "find" (reads) and "assign" (writes). The caller
// owns the driver doc write, since it differs between createBooking,
// completing a trip and adding a new driver.

export interface FreeDriverPick {
  driver: QueryDocumentSnapshot<DriverDoc> | null;
  // Drivers flagged available that still hold an open trip. The caller
  // flips them back to busy so the next booking doesn't trip over them.
  stale: QueryDocumentSnapshot<DriverDoc>[];
}

const CANDIDATES = 10;

// isAvailable is only a shortcut. The bookings are the truth, so every
// candidate is checked for an open trip before it gets picked. Without this,
// a flag flipped by hand in the console (or any bug that leaves it wrong)
// hands a busy driver a second booking.
export async function findFreeDriver(tx: Transaction): Promise<FreeDriverPick> {
  const candidates = await tx.get(
    driversCol.where("isAvailable", "==", true).orderBy("freeSince").limit(CANDIDATES),
  );
  const stale: QueryDocumentSnapshot<DriverDoc>[] = [];
  for (const doc of candidates.docs) {
    if (await hasOpenTrip(tx, doc.id)) {
      stale.push(doc);
      continue;
    }
    return { driver: doc, stale };
  }
  return { driver: null, stale };
}

export async function hasOpenTrip(tx: Transaction, driverId: string, exceptBookingId?: string): Promise<boolean> {
  const snap = await tx.get(
    bookingsCol.where("driverId", "==", driverId).where("status", "in", [...HOLDING_STATUSES]).limit(2),
  );
  return snap.docs.some((d) => d.id !== exceptBookingId);
}

export async function findOldestWaiting(tx: Transaction): Promise<QueryDocumentSnapshot<BookingDoc> | null> {
  const snap = await tx.get(bookingsCol.where("status", "==", "requested").orderBy("createdAt").limit(1));
  return snap.empty ? null : snap.docs[0];
}

export function assignWaitingBooking(
  tx: Transaction,
  booking: QueryDocumentSnapshot<BookingDoc>,
  driverId: string,
  driver: DriverDoc,
  now: Timestamp,
): void {
  const data = booking.data();
  tx.update(booking.ref, {
    status: "driver_assigned",
    driverId,
    statusHistory: [...data.statusHistory, { status: "driver_assigned", at: now }],
    updatedAt: now,
  });
  tx.update(trackingCol.doc(data.trackingToken), {
    status: "driver_assigned",
    driver: driverSnapshot(driver),
    updatedAt: now,
  });
}
