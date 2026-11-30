import { existsSync, readFileSync } from "node:fs";
import { join } from "node:path";

// Imported first by every script, before firebase-admin is initialised, so
// the project id is in place when initializeApp() runs.
//
// Order: --project flag, then GCLOUD_PROJECT, then the default in .firebaserc.
// Set FIRESTORE_EMULATOR_HOST=127.0.0.1:8080 to run against the emulator.

function projectFromArgs(): string | undefined {
  const i = process.argv.indexOf("--project");
  return i >= 0 ? process.argv[i + 1] : undefined;
}

function projectFromFirebaserc(): string | undefined {
  const path = join(__dirname, "..", "..", "..", ".firebaserc");
  if (!existsSync(path)) return undefined;
  try {
    return JSON.parse(readFileSync(path, "utf8"))?.projects?.default;
  } catch {
    return undefined;
  }
}

const projectId = projectFromArgs() ?? process.env.GCLOUD_PROJECT ?? projectFromFirebaserc();
if (!projectId) {
  console.error("No Firebase project. Pass --project <id> or run `firebase use <id>` in the repo root.");
  process.exit(1);
}
process.env.GCLOUD_PROJECT = projectId;

const target = process.env.FIRESTORE_EMULATOR_HOST ? `emulator ${process.env.FIRESTORE_EMULATOR_HOST}` : "LIVE Firestore";
console.log(`project ${projectId} (${target})`);
