import { QueryDocumentSnapshot, Timestamp, Transaction } from "firebase-admin/firestore";
import { BookingDoc, DriverDoc, bookingsCol, driverSnapshot, driversCol, trackingCol } from "./firestore";

// Firestore transactions need every read before the first write, so these
// helpers are split into "find" (reads) and "assign" (writes). The caller
// owns the driver doc write, since it differs between createBooking,
// completing a trip and adding a new driver.

export async function findFreeDriver(tx: Transaction): Promise<QueryDocumentSnapshot<DriverDoc> | null> {
  const snap = await tx.get(driversCol.where("isAvailable", "==", true).orderBy("freeSince").limit(1));
  return snap.empty ? null : snap.docs[0];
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
