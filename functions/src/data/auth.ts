import { CallableRequest, HttpsError } from "firebase-functions/v2/https";
import { driversCol } from "./firestore";

export async function requireDriver(req: CallableRequest<unknown>): Promise<string> {
  if (!req.auth) throw new HttpsError("unauthenticated", "Sign in first");

  const claim = req.auth.token.driverId;
  if (typeof claim === "string" && claim.length > 0) return claim;

  // Right after linkDriver the app may still hold a token without the claim.
  // Falling back to the authUid lookup saves a confusing failure there.
  const snap = await driversCol.where("authUid", "==", req.auth.uid).limit(1).get();
  if (!snap.empty) return snap.docs[0].id;

  throw new HttpsError("permission-denied", "This account isn't a registered driver");
}

export function requireString(value: unknown, field: string): string {
  if (typeof value !== "string" || value.trim().length === 0) {
    throw new HttpsError("invalid-argument", `${field} is required`);
  }
  return value.trim();
}
