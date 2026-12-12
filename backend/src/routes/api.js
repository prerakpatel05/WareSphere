const express = require('express');
const { HttpError, requireRole } = require('../middleware/auth');

const VALID_TASK_STATUSES = new Set(['pending', 'inProgress', 'completed', 'cancelled']);
const VALID_TASK_PRIORITIES = new Set(['low', 'medium', 'high', 'urgent']);
const UID_PATTERN = /^[A-Za-z0-9_-]{3,128}$/;

function createApiRouter({ warehouseService, authenticate, getFirebaseState }) {
  const router = express.Router();

  // Public health check
  router.get('/health', (req, res) => {
    const fb = getFirebaseState();
    res.status(200).json({
      status: fb.initialized ? 'ok' : 'degraded',
      service: 'waresphere-backend',
      firebaseInitialized: fb.initialized,
      ...(fb.error ? { firebaseWarning: 'Firebase Admin not initialized; check credentials.' } : {}),
      uptimeSeconds: Math.floor(process.uptime()),
      timestamp: new Date().toISOString(),
    });
  });

  // Authenticated active user dashboard summary (role-scoped)
  router.get('/dashboard', authenticate, async (req, res, next) => {
    try {
      const data = await warehouseService.getDashboard(req.user);
      res.status(200).json(data);
    } catch (err) {
      next(err);
    }
  });

  // Active users: low-stock inventory report
  router.get('/inventory/low-stock', authenticate, async (req, res, next) => {
    try {
      let multiplier = 1;
      if (req.query.multiplier !== undefined) {
        multiplier = Number.parseFloat(String(req.query.multiplier));
        if (!Number.isFinite(multiplier) || multiplier < 1 || multiplier > 5) {
          throw new HttpError(400, 'Invalid multiplier. Expected a number between 1 and 5.');
        }
      }

      let limit = 50;
      if (req.query.limit !== undefined) {
        limit = Number.parseInt(String(req.query.limit), 10);
        if (!Number.isInteger(limit) || limit < 1 || limit > 200) {
          throw new HttpError(400, 'Invalid limit. Expected an integer between 1 and 200.');
        }
      }

      const data = await warehouseService.getLowStockInventory({ multiplier, limit });
      res.status(200).json(data);
    } catch (err) {
      next(err);
    }
  });

  // Worker performance: admins can view any worker; active workers can view only their own
  router.get('/workers/:uid/performance', authenticate, async (req, res, next) => {
    try {
      const uid = String(req.params.uid || '').trim();
      if (!UID_PATTERN.test(uid)) {
        throw new HttpError(400, 'Invalid worker UID format.');
      }
      if (req.user.role !== 'admin' && req.user.uid !== uid) {
        throw new HttpError(403, 'Workers may only view their own performance metrics.');
      }

      const data = await warehouseService.getWorkerPerformance(uid);
      res.status(200).json(data);
    } catch (err) {
      next(err);
    }
  });

  // Admin-only task report
  router.get('/reports/tasks', authenticate, requireRole('admin'), async (req, res, next) => {
    try {
      const status = req.query.status !== undefined ? String(req.query.status).trim() : undefined;
      if (status && !VALID_TASK_STATUSES.has(status)) {
        throw new HttpError(400, 'Invalid status filter.');
      }

      const priority =
        req.query.priority !== undefined ? String(req.query.priority).trim() : undefined;
      if (priority && !VALID_TASK_PRIORITIES.has(priority)) {
        throw new HttpError(400, 'Invalid priority filter.');
      }

      const workerId =
        req.query.workerId !== undefined ? String(req.query.workerId).trim() : undefined;
      if (workerId && !UID_PATTERN.test(workerId)) {
        throw new HttpError(400, 'Invalid workerId format.');
      }

      let from;
      if (req.query.from !== undefined) {
        from = new Date(String(req.query.from));
        if (Number.isNaN(from.getTime())) {
          throw new HttpError(400, 'Invalid "from" ISO date.');
        }
      }

      let to;
      if (req.query.to !== undefined) {
        to = new Date(String(req.query.to));
        if (Number.isNaN(to.getTime())) {
          throw new HttpError(400, 'Invalid "to" ISO date.');
        }
      }

      if (from && to && from > to) {
        throw new HttpError(400, '"from" date must be earlier than "to" date.');
      }

      let limit = 100;
      if (req.query.limit !== undefined) {
        limit = Number.parseInt(String(req.query.limit), 10);
        if (!Number.isInteger(limit) || limit < 1 || limit > 500) {
          throw new HttpError(400, 'Invalid limit. Expected an integer between 1 and 500.');
        }
      }

      const data = await warehouseService.getTaskReport({
        status,
        priority,
        workerId,
        from,
        to,
        limit,
      });
      res.status(200).json(data);
    } catch (err) {
      next(err);
    }
  });

  return router;
}

module.exports = { createApiRouter };
