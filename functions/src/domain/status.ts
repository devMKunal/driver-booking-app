export const TRIP_STATUSES = [
  "requested",
  "driver_assigned",
  "on_the_way",
  "arrived_at_pickup",
  "trip_started",
  "completed",
] as const;

export type TripStatus = (typeof TRIP_STATUSES)[number];

// Statuses a driver can move a trip into. "requested" and "driver_assigned"
// are set by the backend only.
export const DRIVER_SETTABLE: readonly TripStatus[] = [
  "on_the_way",
  "arrived_at_pickup",
  "trip_started",
  "completed",
];

// The driver is physically on this trip. Location is accepted only here.
export const ACTIVE_STATUSES: readonly TripStatus[] = [
  "on_the_way",
  "arrived_at_pickup",
  "trip_started",
];

export function isTripStatus(value: unknown): value is TripStatus {
  return typeof value === "string" && (TRIP_STATUSES as readonly string[]).includes(value);
}

export function nextStatus(current: TripStatus): TripStatus | null {
  const i = TRIP_STATUSES.indexOf(current);
  return i < TRIP_STATUSES.length - 1 ? TRIP_STATUSES[i + 1] : null;
}

// Only the very next step. Skipping is never allowed, so a double tap on
// "Arrived" can't jump the trip straight to "started".
export function canTransition(from: TripStatus, to: TripStatus): boolean {
  return nextStatus(from) === to;
}

export function isActive(status: TripStatus): boolean {
  return ACTIVE_STATUSES.includes(status);
}

// Busy rule: a driver holding any trip that isn't completed is not free.
export const HOLDING_STATUSES: readonly TripStatus[] = [
  "driver_assigned",
  "on_the_way",
  "arrived_at_pickup",
  "trip_started",
];

export function holdsDriver(status: TripStatus): boolean {
  return HOLDING_STATUSES.includes(status);
}
