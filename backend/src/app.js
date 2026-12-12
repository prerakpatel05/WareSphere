const express = require('express');
const cors = require('cors');
const helmet = require('helmet');
const rateLimit = require('express-rate-limit');
const config = require('./config');
const { createAuthMiddleware } = require('./middleware/auth');
const { createTimeoutMiddleware } = require('./middleware/timeout');
const { notFoundHandler, errorHandler } = require('./middleware/errorHandler');
const { WarehouseService } = require('./services/warehouseService');
const { createApiRouter } = require('./routes/api');

function createApp({
  auth,
  db,
  getFirebaseState = () => ({ initialized: Boolean(auth && db), error: null }),
  nowProvider = () => new Date(),
  rateLimitMaxRequests = config.rateLimitMaxRequests,
  rateLimitWindowMs = config.rateLimitWindowMs,
  requestTimeoutMs = config.requestTimeoutMs,
} = {}) {
  const app = express();

  app.use(helmet());
  app.use(cors());
  app.use(express.json({ limit: '256kb' }));
  app.use(createTimeoutMiddleware(requestTimeoutMs));

  const limiter = rateLimit({
    windowMs: rateLimitWindowMs,
    max: rateLimitMaxRequests,
    standardHeaders: true,
    legacyHeaders: false,
    message: {
      error: 'Too many requests',
      message: 'Rate limit exceeded. Please try again later.',
    },
  });
  app.use('/api', limiter);

  const authenticate = createAuthMiddleware({ auth, db });
  const warehouseService = new WarehouseService(db, nowProvider);

  app.use(
    '/api',
    createApiRouter({
      warehouseService,
      authenticate,
      getFirebaseState,
    })
  );

  app.use(notFoundHandler);
  app.use(errorHandler);

  return app;
}

module.exports = { createApp };
