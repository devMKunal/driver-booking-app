import { getAuth } from "firebase-admin/auth";
import { Timestamp } from "firebase-admin/firestore";
import { CallableRequest, HttpsError, onCall } from "firebase-functions/v2/https";
import { logger } from "firebase-functions/v2";
import { DriverSnapshot, driverSnapshot, driversCol } from "../data/firestore";
import { callableOptions } from "./options";

export interface LinkDriverResult {
  driverId: string;
  driver: DriverSnapshot;
}

// Called right after phone sign-in. The app must refresh the ID token after
// this returns (getIdToken(true)), otherwise the security rules won't see
// the driverId claim yet.
export async function linkDriverHandler(req: CallableRequest<unknown>): Promise<LinkDriverResult> {
  if (!req.auth) throw new HttpsError("unauthenticated", "Sign in first");

  const phone = req.auth.token.phone_number;
  if (typeof phone !== "string" || phone.length === 0) {
    throw new HttpsError("failed-precondition", "Sign in with a phone number");
  }

  const snap = await driversCol.where("phone", "==", phone).limit(1).get();
  if (snap.empty) {
    logger.warn("sign-in from unknown number", { uid: req.auth.uid });
    throw new HttpsError("permission-denied", "This number isn't registered as a driver");
  }

  const doc = snap.docs[0];
  const driver = doc.data();

  if (driver.authUid !== req.auth.uid) {
    await doc.ref.update({ authUid: req.auth.uid, updatedAt: Timestamp.now() });
  }
  if (req.auth.token.driverId !== doc.id) {
    await getAuth().setCustomUserClaims(req.auth.uid, { driverId: doc.id });
  }

  return { driverId: doc.id, driver: driverSnapshot(driver) };
}

export const linkDriver = onCall(callableOptions, linkDriverHandler);
