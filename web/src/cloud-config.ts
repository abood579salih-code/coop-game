/**
 * CLOUD SAVE SETUP (Firebase Firestore, free Spark plan). Empty = cloud save off: the game saves in this browser only,
 * makes no network calls and shows no cloud icon.
 *
 * To turn it on:
 *  1. https://console.firebase.google.com -> Add project (Google Analytics not needed).
 *  2. Build -> Firestore Database -> Create database (any location, start in production mode).
 *  3. Firestore -> Rules tab, replace everything with this and Publish:
 *
 *       rules_version = '2';
 *       service cloud.firestore {
 *         match /databases/{database}/documents {
 *           match /saves/{name} {
 *             allow get: if true;
 *             allow create, update: if request.resource.data.data is string
 *                                   && request.resource.data.data.size() < 200000;
 *           }
 *         }
 *       }
 *
 *     (Anyone who knows a name can read or update that save; nobody can list the names or delete a save.
 *      Fine for a game among friends.)
 *  4. Project settings (gear) -> General -> Your apps -> Web app (</>) -> register (no hosting needed).
 *     It shows a `firebaseConfig = { apiKey: "...", authDomain: ..., projectId: "...", ... }`.
 *  5. Paste ONLY apiKey and projectId below (keep the quotes). The api key of a web app is not a secret:
 *     it only says which project to talk to; the rules above decide what is allowed.
 *
 * Saves are stored as documents saves/<name in lowercase> with fields data (the save as JSON text), updated
 * (ms time), rev (counts up on every upload) and v (save format). See src/cloud.ts.
 */
export const FIREBASE = {
  apiKey: '',
  projectId: '',
};
