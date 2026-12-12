const test = require('node:test');
const assert = require('node:assert/strict');
const request = require('supertest');
const { createApp } = require('../src/app');

function createMockFirestore(initialData = {}) {
  const store = {};
  for (const [col, docs] of Object.entries(initialData)) {
    store[col] = { ...docs };
  }

  function makeQuery(colName, filters = []) {
    return {
      where(field, op, value) {
        return makeQuery(colName, [...filters, { field, op, value }]);
      },
      async get() {
        const col = store[colName] || {};
        const docs = Object.entries(col)
          .filter(([, docData]) =>
            filters.every((f) => {
              const v = docData[f.field];
              if (f.op === '==') return v === f.value;
              if (f.op === 'array-contains') return Array.isArray(v) && v.includes(f.value);
              return true;
            })
          )
          .map(([id, docData]) => ({
            id,
            exists: true,
            data: () => ({ ...docData }),
          }));
        return { docs, empty: docs.length === 0, size: docs.length };
      },
    };
  }

  return {
    collection(colName) {
      return {
        doc(id) {
          return {
            async get() {
              const col = store[colName] || {};
              if (!Object.prototype.hasOwnProperty.call(col, id)) {
                return { id, exists: false, data: () => undefined };
              }
              return { id, exists: true, data: () => ({ ...col[id] }) };
            },
          };
        },
        ...makeQuery(colName),
      };
    },
  };
}

function buildTestHarness({ rateLimitMaxRequests = 100, requestTimeoutMs = 5000 } = {}) {
  const now = new Date('2026-12-11T10:00:00.000Z');
  const yesterday = new Date('2026-12-10T10:00:00.000Z');
  const tomorrow = new Date('2026-12-12T10:00:00.000Z');

  const db = createMockFirestore({
    users: {
      admin1: {
        id: 'admin1',
        name: 'Alice Admin',
        email: 'admin@waresphere.test',
        role: 'admin',
        status: 'active',
        isActive: true,
      },
      worker1: {
        id: 'worker1',
        name: 'Bob Worker',
        email: 'worker1@waresphere.test',
        role: 'worker',
        status: 'active',
        isActive: true,
        department: 'Inbound',
      },
      worker2: {
        id: 'worker2',
        name: 'Cara Worker',
        email: '',
        phone: '+919999900002',
        role: 'worker',
        status: 'active',
        isActive: true,
      },
      pending1: {
        id: 'pending1',
        name: 'Paula Pending',
        role: 'worker',
        status: 'pending',
        isActive: false,
      },
      inactive1: {
        id: 'inactive1',
        name: 'Ian Inactive',
        role: 'worker',
        status: 'inactive',
        isActive: false,
      },
    },
    products: {
      p1: { id: 'p1', name: 'Steel Bolts', sku: 'SB-01', quantity: 2, minStockLevel: 10, category: 'Hardware', zoneId: 'z1' },
      p2: { id: 'p2', name: 'Copper Wire', sku: 'CW-02', quantity: 50, minStockLevel: 10, category: 'Electrical', zoneId: 'z1' },
      p3: { id: 'p3', name: 'Safety Gloves', sku: 'SG-03', quantity: 10, minStockLevel: 10, category: 'PPE', zoneId: 'z2' },
    },
    vehicles: {
      v1: { id: 'v1', name: 'Forklift 1', status: 'available' },
      v2: { id: 'v2', name: 'Truck 2', status: 'inUse' },
    },
    zones: {
      z1: { id: 'z1', name: 'Zone A', isActive: true },
      z2: { id: 'z2', name: 'Zone B', isActive: false },
    },
    tasks: {
      t1: {
        id: 't1',
        title: 'Inspect Dock A',
        type: 'pick',
        priority: 'high',
        status: 'pending',
        assignedWorkerId: 'worker1',
        assignedWorkerIds: ['worker1'],
        dueDate: yesterday,
        createdAt: yesterday,
      },
      t2: {
        id: 't2',
        title: 'Load Pallet',
        type: 'load',
        priority: 'medium',
        status: 'completed',
        assignedWorkerId: 'worker1',
        assignedWorkerIds: ['worker1'],
        dueDate: tomorrow,
        completedDate: now,
        createdAt: yesterday,
      },
      t3: {
        id: 't3',
        title: 'Cycle Count',
        type: 'audit',
        priority: 'low',
        status: 'inProgress',
        assignedWorkerId: 'worker2',
        assignedWorkerIds: ['worker2'],
        dueDate: tomorrow,
        createdAt: now,
      },
    },
    worker_presence: {
      worker1: { uid: 'worker1', status: 'online', lastHeartbeatAt: now },
      worker2: { uid: 'worker2', status: 'inactive', lastHeartbeatAt: now },
    },
  });

  const auth = {
    async verifyIdToken(token) {
      if (token === 'token-admin1') return { uid: 'admin1', email: 'admin@waresphere.test' };
      if (token === 'token-worker1') return { uid: 'worker1', email: 'worker1@waresphere.test' };
      if (token === 'token-pending1') return { uid: 'pending1' };
      if (token === 'token-inactive1') return { uid: 'inactive1' };
      if (token === 'token-missing') return { uid: 'noSuchUser' };
      throw new Error('Invalid token');
    },
  };

  const app = createApp({
    auth,
    db,
    nowProvider: () => now,
    rateLimitMaxRequests,
    requestTimeoutMs,
  });

  return { app, db };
}

test('GET /api/health returns 200 ok', async () => {
  const { app } = buildTestHarness();
  const res = await request(app).get('/api/health');
  assert.equal(res.status, 200);
  assert.equal(res.body.status, 'ok');
  assert.equal(res.body.firebaseInitialized, true);
});

test('Authentication enforces token, valid profile, and active status', async () => {
  const { app } = buildTestHarness();

  const noHeader = await request(app).get('/api/dashboard');
  assert.equal(noHeader.status, 401);

  const badToken = await request(app)
    .get('/api/dashboard')
    .set('Authorization', 'Bearer bad');
  assert.equal(badToken.status, 401);

  const missingProfile = await request(app)
    .get('/api/dashboard')
    .set('Authorization', 'Bearer token-missing');
  assert.equal(missingProfile.status, 403);

  const pendingRes = await request(app)
    .get('/api/dashboard')
    .set('Authorization', 'Bearer token-pending1');
  assert.equal(pendingRes.status, 403);

  const inactiveRes = await request(app)
    .get('/api/dashboard')
    .set('Authorization', 'Bearer token-inactive1');
  assert.equal(inactiveRes.status, 403);
});

test('GET /api/dashboard returns full summary for admin and scoped summary for worker', async () => {
  const { app } = buildTestHarness();

  const adminRes = await request(app)
    .get('/api/dashboard')
    .set('Authorization', 'Bearer token-admin1');
  assert.equal(adminRes.status, 200);
  assert.equal(adminRes.body.role, 'admin');
  assert.deepEqual(adminRes.body.summary.products, { total: 3, lowStock: 2 });
  assert.deepEqual(adminRes.body.summary.workers, {
    active: 2,
    total: 4,
    pending: 1,
    inactive: 1,
    onlineNow: 1,
  });
  assert.equal(adminRes.body.summary.vehicles.total, 2);
  assert.equal(adminRes.body.summary.vehicles.inUse, 1);
  assert.equal(adminRes.body.summary.zones.total, 2);
  assert.equal(adminRes.body.summary.zones.active, 1);
  assert.equal(adminRes.body.summary.tasks.pending, 1);
  assert.equal(adminRes.body.summary.tasks.overdue, 1);
  assert.equal(adminRes.body.summary.tasks.inProgress, 1);
  assert.equal(adminRes.body.summary.tasks.completedToday, 1);

  const workerRes = await request(app)
    .get('/api/dashboard')
    .set('Authorization', 'Bearer token-worker1');
  assert.equal(workerRes.status, 200);
  assert.equal(workerRes.body.role, 'worker');
  assert.equal(workerRes.body.summary.products, undefined);
  assert.equal(workerRes.body.summary.tasks.total, 2);
});

test('GET /api/inventory/low-stock returns sorted low-stock items and validates params', async () => {
  const { app } = buildTestHarness();

  const res = await request(app)
    .get('/api/inventory/low-stock')
    .set('Authorization', 'Bearer token-worker1');
  assert.equal(res.status, 200);
  assert.equal(res.body.count, 2);
  assert.equal(res.body.items[0].id, 'p1');
  assert.equal(res.body.items[1].id, 'p3');

  const badMult = await request(app)
    .get('/api/inventory/low-stock?multiplier=99')
    .set('Authorization', 'Bearer token-admin1');
  assert.equal(badMult.status, 400);
});

test('GET /api/workers/:uid/performance enforces self/admin access and validates UID', async () => {
  const { app } = buildTestHarness();

  // Admin can read any worker
  const adminRead = await request(app)
    .get('/api/workers/worker1/performance')
    .set('Authorization', 'Bearer token-admin1');
  assert.equal(adminRead.status, 200);
  assert.equal(adminRead.body.metrics.total, 2);
  assert.equal(adminRead.body.metrics.completed, 1);
  assert.equal(adminRead.body.metrics.completionRate, 50);

  // Worker can read own performance
  const selfRead = await request(app)
    .get('/api/workers/worker1/performance')
    .set('Authorization', 'Bearer token-worker1');
  assert.equal(selfRead.status, 200);

  // Worker cannot read another worker's performance
  const crossRead = await request(app)
    .get('/api/workers/worker2/performance')
    .set('Authorization', 'Bearer token-worker1');
  assert.equal(crossRead.status, 403);

  // Invalid UID returns 400; missing worker returns 404
  const invalidUid = await request(app)
    .get('/api/workers/!!/performance')
    .set('Authorization', 'Bearer token-admin1');
  assert.equal(invalidUid.status, 400);

  const missingUid = await request(app)
    .get('/api/workers/nonexistent99/performance')
    .set('Authorization', 'Bearer token-admin1');
  assert.equal(missingUid.status, 404);
});

test('GET /api/reports/tasks is restricted to active admins and validates filters', async () => {
  const { app } = buildTestHarness();

  const workerRes = await request(app)
    .get('/api/reports/tasks')
    .set('Authorization', 'Bearer token-worker1');
  assert.equal(workerRes.status, 403);

  const adminAll = await request(app)
    .get('/api/reports/tasks')
    .set('Authorization', 'Bearer token-admin1');
  assert.equal(adminAll.status, 200);
  assert.equal(adminAll.body.summary.total, 3);
  assert.equal(adminAll.body.byPriority.high, 1);

  const filtered = await request(app)
    .get('/api/reports/tasks?status=completed&workerId=worker1')
    .set('Authorization', 'Bearer token-admin1');
  assert.equal(filtered.status, 200);
  assert.equal(filtered.body.count, 1);
  assert.equal(filtered.body.items[0].id, 't2');

  const badStatus = await request(app)
    .get('/api/reports/tasks?status=unknown')
    .set('Authorization', 'Bearer token-admin1');
  assert.equal(badStatus.status, 400);
});

test('Rate limiter returns 429 when max requests exceeded', async () => {
  const { app } = buildTestHarness({ rateLimitMaxRequests: 2 });
  assert.equal((await request(app).get('/api/health')).status, 200);
  assert.equal((await request(app).get('/api/health')).status, 200);
  const limited = await request(app).get('/api/health');
  assert.equal(limited.status, 429);
});
