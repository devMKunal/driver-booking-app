export interface Place {
  lat: number;
  lng: number;
  label: string;
}

export interface BookingInput {
  guestName: string;
  guestPhone: string; // E.164, +91XXXXXXXXXX
  pickup: Place;
  drop: Place;
  pickupAt: Date;
}

export type FieldErrors = Record<string, string>;

export type ValidationResult =
  | { ok: true; value: BookingInput }
  | { ok: false; errors: FieldErrors };

// A few minutes of slack so a slow phone clock or a slow network doesn't
// reject a booking made for "now".
const PAST_GRACE_MS = 5 * 60 * 1000;
const MAX_AHEAD_MS = 30 * 24 * 60 * 60 * 1000;
const MIN_TRIP_METERS = 100;

export function normalizeIndianMobile(raw: unknown): string | null {
  if (typeof raw !== "string") return null;
  let digits = raw.replace(/[\s\-()]/g, "");
  if (digits.startsWith("+91")) digits = digits.slice(3);
  else if (digits.length === 12 && digits.startsWith("91")) digits = digits.slice(2);
  else if (digits.length === 11 && digits.startsWith("0")) digits = digits.slice(1);
  return /^[6-9]\d{9}$/.test(digits) ? `+91${digits}` : null;
}

export function parsePlace(raw: unknown): Place | null {
  if (typeof raw !== "object" || raw === null) return null;
  const { lat, lng, label } = raw as Record<string, unknown>;
  if (typeof lat !== "number" || !Number.isFinite(lat) || lat < -90 || lat > 90) return null;
  if (typeof lng !== "number" || !Number.isFinite(lng) || lng < -180 || lng > 180) return null;
  if (typeof label !== "string") return null;
  const trimmed = label.trim();
  if (trimmed.length === 0 || trimmed.length > 200) return null;
  return { lat, lng, label: trimmed };
}

export function distanceMeters(a: { lat: number; lng: number }, b: { lat: number; lng: number }): number {
  const R = 6371000;
  const toRad = (d: number) => (d * Math.PI) / 180;
  const dLat = toRad(b.lat - a.lat);
  const dLng = toRad(b.lng - a.lng);
  const h =
    Math.sin(dLat / 2) ** 2 + Math.cos(toRad(a.lat)) * Math.cos(toRad(b.lat)) * Math.sin(dLng / 2) ** 2;
  return 2 * R * Math.asin(Math.sqrt(h));
}

// pickupAt comes in as epoch millis (DateTime.millisecondsSinceEpoch on the
// Flutter side), so there's no time zone guessing on the server.
export function validateBookingInput(raw: unknown, now: Date = new Date()): ValidationResult {
  const errors: FieldErrors = {};
  const data = (typeof raw === "object" && raw !== null ? raw : {}) as Record<string, unknown>;

  const name = typeof data.guestName === "string" ? data.guestName.trim() : "";
  if (name.length < 2) errors.guestName = "Name is required";
  else if (name.length > 60) errors.guestName = "Name is too long";

  const phone = normalizeIndianMobile(data.guestPhone);
  if (!phone) errors.guestPhone = "Enter a valid 10 digit mobile number";

  const pickup = parsePlace(data.pickup);
  if (!pickup) errors.pickup = "Pick a pickup point";

  const drop = parsePlace(data.drop);
  if (!drop) errors.drop = "Pick a drop point";

  if (pickup && drop && distanceMeters(pickup, drop) < MIN_TRIP_METERS) {
    errors.drop = "Drop must be different from pickup";
  }

  let pickupAt: Date | null = null;
  if (typeof data.pickupAt !== "number" || !Number.isFinite(data.pickupAt)) {
    errors.pickupAt = "Pickup time is required";
  } else {
    pickupAt = new Date(data.pickupAt);
    if (pickupAt.getTime() < now.getTime() - PAST_GRACE_MS) {
      errors.pickupAt = "Pickup time can't be in the past";
    } else if (pickupAt.getTime() > now.getTime() + MAX_AHEAD_MS) {
      errors.pickupAt = "Pickup time must be within 30 days";
    }
  }

  if (Object.keys(errors).length > 0) return { ok: false, errors };

  return {
    ok: true,
    value: { guestName: name, guestPhone: phone!, pickup: pickup!, drop: drop!, pickupAt: pickupAt! },
  };
}

// The app makes one random id per booking attempt and sends the same one on
// every retry. Long enough that it can't be guessed, because a replay hands
// back the tracking token.
const REQUEST_ID = /^[A-Za-z0-9_-]{16,64}$/;

// undefined means the caller didn't send one (older app build), null means
// it sent something unusable.
export function parseRequestId(raw: unknown): string | null | undefined {
  if (raw === undefined || raw === null) return undefined;
  return typeof raw === "string" && REQUEST_ID.test(raw) ? raw : null;
}

export function parseCoordinates(raw: unknown): { lat: number; lng: number; accuracy: number | null } | null {
  if (typeof raw !== "object" || raw === null) return null;
  const { lat, lng, accuracy } = raw as Record<string, unknown>;
  if (typeof lat !== "number" || !Number.isFinite(lat) || lat < -90 || lat > 90) return null;
  if (typeof lng !== "number" || !Number.isFinite(lng) || lng < -180 || lng > 180) return null;
  if (accuracy !== undefined && accuracy !== null && (typeof accuracy !== "number" || accuracy < 0)) return null;
  return { lat, lng, accuracy: typeof accuracy === "number" ? accuracy : null };
}
