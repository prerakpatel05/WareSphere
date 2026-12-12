const config = require('./config');
const {
  initFirebaseAdmin,
  verifyFirestoreAccess,
  getFirebaseState,
} = require('./firebase');
const { createApp } = require('./app');
const { NotificationWorker } = require('./services/notificationWorker');

const firebase = initFirebaseAdmin();
if (!firebase.initialized) {
  console.warn(
    `[WareSphere Backend] Firebase Admin not initialized: ${firebase.error}`
  );
  console.warn(
    '[WareSphere Backend] /api/health stays available in degraded mode; configure FIREBASE_SERVICE_ACCOUNT_PATH in backend/.env to enable authenticated routes and push notifications.'
  );
}

const app = createApp({
  auth: firebase.auth,
  db: firebase.db,
  getFirebaseState,
});

let notificationWorker = null;

async function startServices() {
  if (!firebase.initialized) {
    return;
  }
  const check = await verifyFirestoreAccess(firebase.db);
  if (!check.ok) {
    console.error(
      `[WareSphere Backend] Firestore Admin SDK read check failed: ${check.error}`
    );
    return;
  }
  console.log('[WareSphere Backend] Firestore Admin SDK read check passed.');
  if (config.enableNotificationWorker) {
    notificationWorker = new NotificationWorker({
      db: firebase.db,
      messaging: firebase.messaging,
      deadlineScanIntervalMs: config.deadlineScanIntervalMs,
      deadlineApproachingHours: config.deadlineApproachingHours,
      overdueScanIntervalMs: config.overdueScanIntervalMs,
    });
    notificationWorker.start();
    console.log('[WareSphere Backend] Push notification listeners started.');
  }
}

const server = app.listen(config.port, config.host, () => {
  console.log(
    `[WareSphere Backend] Listening on http://${config.host}:${config.port}`
  );
  startServices().catch((err) => {
    console.error('[WareSphere Backend] Service startup error:', err.message);
  });
});

function shutdown() {
  if (notificationWorker) {
    notificationWorker.stop();
  }
  server.close(() => process.exit(0));
}

process.on('SIGINT', shutdown);
process.on('SIGTERM', shutdown);

module.exports = { app, server, notificationWorker };
