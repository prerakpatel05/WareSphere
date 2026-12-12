const path = require('path');
require('dotenv').config({ path: path.resolve(__dirname, '../.env') });

function intEnv(name, fallback) {
  const raw = process.env[name];
  if (!raw) return fallback;
  const parsed = Number.parseInt(raw, 10);
  return Number.isFinite(parsed) && parsed > 0 ? parsed : fallback;
}

module.exports = {
  port: intEnv('PORT', 4000),
  host: process.env.HOST || '127.0.0.1',
  nodeEnv: process.env.NODE_ENV || 'development',
  requestTimeoutMs: intEnv('REQUEST_TIMEOUT_MS', 10000),
  rateLimitWindowMs: intEnv('RATE_LIMIT_WINDOW_MS', 60000),
  rateLimitMaxRequests: intEnv('RATE_LIMIT_MAX_REQUESTS', 120),
  firebaseProjectId: process.env.FIREBASE_PROJECT_ID || 'waresphere-dev',
  serviceAccountPath:
    process.env.FIREBASE_SERVICE_ACCOUNT_PATH ||
    process.env.GOOGLE_APPLICATION_CREDENTIALS ||
    '',
  enableNotificationWorker: process.env.ENABLE_NOTIFICATION_WORKER !== 'false',
  deadlineScanIntervalMs: intEnv('DEADLINE_SCAN_INTERVAL_MS', 300000),
  deadlineApproachingHours: intEnv('DEADLINE_APPROACHING_HOURS', 4),
  overdueScanIntervalMs: intEnv('OVERDUE_SCAN_INTERVAL_MS', 300000),
};
