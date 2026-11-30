import { getApps, initializeApp } from "firebase-admin/app";
import { CollectionReference, Timestamp, getFirestore } from "firebase-admin/firestore";
import { Place } from "../domain/validation";
import { TripStatus } from "../domain/status";

if (getApps().length === 0) initializeApp();

export const db = getFirestore();

export interface DriverDoc {
  name: string;
  phone: string; // E.164
  vehicleNumber: string;
  isAvailable: boolean;
  // Used to hand out work fairly: the driver who has been free longest goes first.
  freeSince: Timestamp;
  authUid: string | null;
  createdAt: Timestamp;
  updatedAt: Timestamp;
}

export interface StatusEntry {
  status: TripStatus;
  at: Timestamp;
}

export interface BookingDoc {
  reference: string;
  trackingToken: string;
  guestName: string;
  guestPhone: string;
  pickup: Place;
  drop: Place;
  pickupAt: Timestamp;
  status: TripStatus;
  statusHistory: StatusEntry[];
  driverId: string | null;
  createdAt: Timestamp;
  updatedAt: Timestamp;
  completedAt?: Timestamp;
}

// One per createBooking requestId, so a retry finds the booking the first
// call made instead of making another. Only the functions touch it.
export interface BookingRequestDoc {
  bookingId: string;
  trackingToken: string;
  guestPhone: string;
  createdAt: Timestamp;
}

export interface LocationDoc {
  driverId: string;
  lat: number;
  lng: number;
  accuracy: number | null;
  recordedAt: Timestamp;
}

export interface DriverSnapshot {
  name: string;
  phone: string;
  vehicleNumber: string;
}

// Public view of a booking, keyed by the tracking token. Holds only what the
// guest needs to see, so the booking doc itself never has to be readable
// without auth.
export interface TrackingDoc {
  bookingId: string;
  reference: string;
  status: TripStatus;
  pickup: Place;
  drop: Place;
  pickupAt: Timestamp;
  driver: DriverSnapshot | null;
  lastLocation: { lat: number; lng: number } | null;
  lastUpdatedAt: Timestamp | null;
  updatedAt: Timestamp;
}

export const driversCol = db.collection("drivers") as CollectionReference<DriverDoc>;
export const bookingsCol = db.collection("bookings") as CollectionReference<BookingDoc>;
export const trackingCol = db.collection("tracking") as CollectionReference<TrackingDoc>;
export const bookingRequestsCol = db.collection("bookingRequests") as CollectionReference<BookingRequestDoc>;

export function locationsCol(bookingId: string): CollectionReference<LocationDoc> {
  return bookingsCol.doc(bookingId).collection("locations") as CollectionReference<LocationDoc>;
}

export function driverSnapshot(d: DriverDoc): DriverSnapshot {
  return { name: d.name, phone: d.phone, vehicleNumber: d.vehicleNumber };
}
