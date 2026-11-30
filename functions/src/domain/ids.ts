import { randomBytes, randomInt } from "node:crypto";

// No 0/O, 1/I/L, so a guest can read the reference out over the phone.
const REFERENCE_ALPHABET = "23456789ABCDEFGHJKMNPQRSTUVWXYZ";

export function newReference(): string {
  let out = "";
  for (let i = 0; i < 6; i++) out += REFERENCE_ALPHABET[randomInt(REFERENCE_ALPHABET.length)];
  return `DRV-${out}`;
}

// Knowing the token is the permission to see the trip, so it has to be
// unguessable. 24 random bytes -> 32 url-safe chars.
export function newTrackingToken(): string {
  return randomBytes(24).toString("base64url");
}
