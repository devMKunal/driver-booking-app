import "./env";
import { Timestamp } from "firebase-admin/firestore";
import { bookingRequestsCol, bookingsCol, db, driversCol, trackingCol } from "../src/data/firestore";
import { NewDriver, createDriver } from "./drivers";

// These match the test phone numbers set up in Firebase Auth (OTP 123456).
const SEED_DRIVERS: Required<NewDriver>[] = [
  { id: "driver_ramesh", name: "Ramesh Kumar", phone: "+919999900001", vehicleNumber: "MH12AB1234" },
  { id: "driver_suresh", name: "Suresh Patil", phone: "+919999900002", vehicleNumber: "MH14CD5678" },
];

async function main() {
  const reset = process.argv.includes("--reset");

  if (reset) {
    // recursiveDelete also removes the locations subcollections
    await db.recursiveDelete(bookingsCol);
    await db.recursiveDelete(trackingCol);
    await db.recursiveDelete(bookingRequestsCol);
    console.log("deleted all bookings, tracking docs and booking requests");
  }

  for (const d of SEED_DRIVERS) {
    const ref = driversCol.doc(d.id);
    const snap = await ref.get();
    if (!snap.exists) {
      await createDriver(d);
      console.log(`created ${d.id}  ${d.name}  ${d.phone}  ${d.vehicleNumber}`);
      continue;
    }
    // Keep authUid so a driver who already signed in stays linked.
    const now = Timestamp.now();
    await ref.update({
      name: d.name,
      phone: d.phone,
      vehicleNumber: d.vehicleNumber,
      updatedAt: now,
      ...(reset ? { isAvailable: true, freeSince: now } : {}),
    });
    console.log(`updated ${d.id}  ${d.name}  ${d.phone}  ${d.vehicleNumber}`);
  }
}

main().then(
  () => process.exit(0),
  (err) => {
    console.error(err instanceof Error ? err.message : err);
    process.exit(1);
  },
);
