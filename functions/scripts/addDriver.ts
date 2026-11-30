import "./env";
import { parseArgs } from "node:util";
import { createDriver, normalizeDriverPhone, normalizeVehicle } from "./drivers";

const USAGE = 'usage: npm run add-driver -- --name "Asha Rao" --phone 9876543210 --vehicle "KA01 MX 4321" [--id driver_asha]';

async function main() {
  const { values } = parseArgs({
    options: {
      name: { type: "string" },
      phone: { type: "string" },
      vehicle: { type: "string" },
      id: { type: "string" },
      project: { type: "string" },
    },
  });

  const name = values.name?.trim();
  const phone = values.phone ? normalizeDriverPhone(values.phone) : null;
  const vehicle = values.vehicle ? normalizeVehicle(values.vehicle) : "";

  if (!name || !phone || !vehicle) {
    if (values.phone && !phone) console.error(`"${values.phone}" isn't a valid phone number`);
    console.error(USAGE);
    process.exit(1);
  }

  const { id, assignedBookingId } = await createDriver({ id: values.id, name, phone, vehicleNumber: vehicle });
  console.log(`added ${id}  ${name}  ${phone}  ${vehicle}`);
  if (assignedBookingId) console.log(`assigned waiting booking ${assignedBookingId}`);
  console.log("they can sign in once this number can receive an OTP (or is a test number in Firebase Auth)");
}

main().then(
  () => process.exit(0),
  (err) => {
    console.error(err instanceof Error ? err.message : err);
    process.exit(1);
  },
);
