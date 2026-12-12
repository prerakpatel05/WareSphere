const fs = require('fs');
const path = require('path');
const admin = require('firebase-admin');
const config = require('./config');

let initialized = false;
let initError = null;

function hasApplicationDefaultCredentials() {
  if (process.env.GOOGLE_APPLICATION_CREDENTIALS) {
    return fs.existsSync(path.resolve(process.env.GOOGLE_APPLICATION_CREDENTIALS));
  }
  if (
    process.env.K_SERVICE ||
    process.env.FUNCTION_TARGET ||
    process.env.GCE_METADATA_HOST
  ) {
    return true;
  }
  const candidates = [];
  if (process.env.APPDATA) {
    candidates.push(
      path.join(process.env.APPDATA, 'gcloud', 'application_default_credentials.json')
    );
  }
  const home = process.env.HOME || process.env.USERPROFILE;
  if (home) {
    candidates.push(
      path.join(home, '.config', 'gcloud', 'application_default_credentials.json')
    );
  }
  return candidates.some((candidate) => fs.existsSync(candidate));
}

function initFirebaseAdmin() {
  if (admin.apps.length > 0) {
    initialized = true;
    return {
      app: admin.app(),
      auth: admin.auth(),
      db: admin.firestore(),
      messaging: admin.messaging(),
      initialized: true,
      error: null,
    };
  }

  try {
    const credPath = config.serviceAccountPath
      ? path.resolve(config.serviceAccountPath)
      : '';

    if (credPath) {
      if (!fs.existsSync(credPath)) {
        throw new Error(
          `Service account file not found at "${credPath}". Check FIREBASE_SERVICE_ACCOUNT_PATH.`
        );
      }
      const serviceAccount = JSON.parse(fs.readFileSync(credPath, 'utf8'));
      admin.initializeApp({
        credential: admin.credential.cert(serviceAccount),
        projectId: serviceAccount.project_id || config.firebaseProjectId,
      });
    } else if (process.env.FIRESTORE_EMULATOR_HOST) {
      admin.initializeApp({
        projectId: config.firebaseProjectId,
      });
    } else if (hasApplicationDefaultCredentials()) {
      admin.initializeApp({
        credential: admin.credential.applicationDefault(),
        projectId: config.firebaseProjectId,
      });
    } else {
      throw new Error(
        'No Firebase Admin SDK credentials configured. Set FIREBASE_SERVICE_ACCOUNT_PATH in backend/.env or configure host ADC.'
      );
    }

    initialized = true;
    initError = null;
    return {
      app: admin.app(),
      auth: admin.auth(),
      db: admin.firestore(),
      messaging: admin.messaging(),
      initialized: true,
      error: null,
    };
  } catch (err) {
    initialized = false;
    initError = err.message || 'Firebase Admin initialization failed.';
    return {
      app: null,
      auth: null,
      db: null,
      messaging: null,
      initialized: false,
      error: initError,
    };
  }
}

async function verifyFirestoreAccess(db) {
  if (!db) {
    return { ok: false, error: initError || 'Firestore client is unavailable.' };
  }
  try {
    await db.collection('users').limit(1).get();
    initialized = true;
    initError = null;
    return { ok: true, error: null };
  } catch (err) {
    initialized = false;
    initError = err.message || 'Firestore Admin SDK read failed.';
    return { ok: false, error: initError };
  }
}

function getFirebaseState() {
  return { initialized, error: initError };
}

module.exports = {
  initFirebaseAdmin,
  verifyFirestoreAccess,
  getFirebaseState,
  hasApplicationDefaultCredentials,
  admin,
};
