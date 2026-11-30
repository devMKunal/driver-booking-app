import { test } from "node:test";
import assert from "node:assert/strict";
import { TRIP_STATUSES, canTransition, holdsDriver, isActive, isTripStatus, nextStatus } from "../src/domain/status";

test("each status only moves to the next one", () => {
  for (let i = 0; i < TRIP_STATUSES.length; i++) {
    for (let j = 0; j < TRIP_STATUSES.length; j++) {
      assert.equal(canTransition(TRIP_STATUSES[i], TRIP_STATUSES[j]), j === i + 1, `${TRIP_STATUSES[i]} -> ${TRIP_STATUSES[j]}`);
    }
  }
});

test("completed is the end", () => {
  assert.equal(nextStatus("completed"), null);
  assert.equal(nextStatus("trip_started"), "completed");
});

test("location is only accepted between start and complete", () => {
  assert.deepEqual(
    TRIP_STATUSES.filter(isActive),
    ["on_the_way", "arrived_at_pickup", "trip_started"],
  );
});

test("busy rule: assigned and active trips hold the driver", () => {
  assert.deepEqual(
    TRIP_STATUSES.filter(holdsDriver),
    ["driver_assigned", "on_the_way", "arrived_at_pickup", "trip_started"],
  );
});

test("isTripStatus rejects junk", () => {
  assert.equal(isTripStatus("on_the_way"), true);
  assert.equal(isTripStatus("ON_THE_WAY"), false);
  assert.equal(isTripStatus(3), false);
  assert.equal(isTripStatus(undefined), false);
});
