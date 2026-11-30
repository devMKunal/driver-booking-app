import { Timestamp } from "firebase-admin/firestore";
import { assignWaitingBooking, findOldestWaiting } from "../src/data/assignment";
import { DriverDoc, db, driversCol } from "../src/data/firestore";
import { normalizeIndianMobile } from "../src/domain/validation";

export interface NewDriver {
  id?: string;
  name: string;
  phone: string;
  vehicleNumber: string;
}

export function normalizeDriverPhone(raw: string): string | null {
  const indian = normalizeIndianMobile(raw);
  if (indian) return indian;
  const compact = raw.replace(/[\s\-()]/g, "");
  return /^\+\d{8,15}$/.test(compact) ? compact : null;
}

export function normalizeVehicle(raw: string): string {
  return raw.replace(/\s+/g, "").toUpperCase();
}

// Creates the driver and, if a booking is already waiting, hands it to them
// straight away. Otherwise a new driver would sit idle next to a queue.
export async function createDriver(input: NewDriver): Promise<{ id: string; assignedBookingId: string | null }> {
  const ref = input.id ? driversCol.doc(input.id) : driversCol.doc();

  // Returning instead of throwing inside the transaction: a throw makes the
  // SDK roll back in the background, and the script's process.exit can kill
  // that, leaving the emulator holding locks until they time out.
  const result = await db.runTransaction(async (tx) => {
    const existing = await tx.get(driversCol.where("phone", "==", input.phone).limit(1));
    if (!existing.empty) return { duplicateOf: existing.docs[0].id } as const;
    const waiting = await findOldestWaiting(tx);

    const now = Timestamp.now();
    const driver: DriverDoc = {
      name: input.name,
      phone: input.phone,
      vehicleNumber: input.vehicleNumber,
      isAvailable: waiting === null,
      freeSince: now,
      authUid: null,
      createdAt: now,
      updatedAt: now,
    };
    tx.create(ref, driver);
    if (waiting) assignWaitingBooking(tx, waiting, ref.id, driver, now);

    return { id: ref.id, assignedBookingId: waiting?.id ?? null };
  });

  if ("duplicateOf" in result) throw new Error(`a driver with ${input.phone} already exists (${result.duplicateOf})`);
  return result;
}
