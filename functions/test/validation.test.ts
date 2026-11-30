import { test } from "node:test";
import assert from "node:assert/strict";
import { normalizeIndianMobile, parseRequestId, validateBookingInput } from "../src/domain/validation";

const now = new Date("2026-12-01T10:00:00Z");

const valid = {
  guestName: "  Priya Shah ",
  guestPhone: "98765 43210",
  pickup: { lat: 18.5204, lng: 73.8567, label: "Pune Station" },
  drop: { lat: 18.5793, lng: 73.9089, label: "Pune Airport" },
  pickupAt: now.getTime() + 60 * 60 * 1000,
};

test("accepts a normal booking and cleans it up", () => {
  const r = validateBookingInput(valid, now);
  assert.equal(r.ok, true);
  if (!r.ok) return;
  assert.equal(r.value.guestName, "Priya Shah");
  assert.equal(r.value.guestPhone, "+919876543210");
  assert.equal(r.value.pickupAt.getTime(), valid.pickupAt);
});

test("empty input reports every field", () => {
  const r = validateBookingInput({}, now);
  assert.equal(r.ok, false);
  if (r.ok) return;
  assert.deepEqual(Object.keys(r.errors).sort(), ["drop", "guestName", "guestPhone", "pickup", "pickupAt"]);
});

test("rejects pickup time in the past but allows a few minutes of clock drift", () => {
  const past = validateBookingInput({ ...valid, pickupAt: now.getTime() - 10 * 60 * 1000 }, now);
  assert.equal(past.ok, false);
  const drift = validateBookingInput({ ...valid, pickupAt: now.getTime() - 60 * 1000 }, now);
  assert.equal(drift.ok, true);
});

test("rejects drop at the same place as pickup", () => {
  const r = validateBookingInput({ ...valid, drop: { ...valid.pickup, label: "same spot" } }, now);
  assert.equal(r.ok, false);
  if (r.ok) return;
  assert.ok(r.errors.drop);
});

test("rejects coordinates out of range", () => {
  const r = validateBookingInput({ ...valid, pickup: { lat: 91, lng: 73, label: "x" } }, now);
  assert.equal(r.ok, false);
});

test("indian mobile numbers", () => {
  assert.equal(normalizeIndianMobile("9876543210"), "+919876543210");
  assert.equal(normalizeIndianMobile("+91 98765-43210"), "+919876543210");
  assert.equal(normalizeIndianMobile("919876543210"), "+919876543210");
  assert.equal(normalizeIndianMobile("09876543210"), "+919876543210");
  assert.equal(normalizeIndianMobile("5876543210"), null);
  assert.equal(normalizeIndianMobile("98765"), null);
  assert.equal(normalizeIndianMobile(9876543210), null);
});

test("request id is optional but has to look random when sent", () => {
  assert.equal(parseRequestId(undefined), undefined);
  assert.equal(parseRequestId(null), undefined);
  assert.equal(parseRequestId("Zk3_q9-LmP2xYt7wRb4sVa"), "Zk3_q9-LmP2xYt7wRb4sVa");
  assert.equal(parseRequestId("short"), null);
  assert.equal(parseRequestId("has spaces in it but long"), null);
  assert.equal(parseRequestId("x".repeat(65)), null);
  assert.equal(parseRequestId(12345678901234567), null);
});
