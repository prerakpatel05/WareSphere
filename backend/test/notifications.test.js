const test = require('node:test');
const assert = require('node:assert/strict');
const { NotificationWorker } = require('../src/services/notificationWorker');

function createInteractiveFirestore(initial = {}) {
  const data = {
    users: {},
    tasks: {},
    products: {},
    conversations: {},
    notification_dispatch: {},
  };
  const tokens = {}; // uid -> { tokenId: { ... } }
  const listeners = {}; // col -> Set<callback>

  for (const [col, docs] of Object.entries(initial)) {
    data[col] = { ...docs };
  }

  function makeTokenDocRef(uid, tokenId) {
    return {
      id: tokenId,
      async delete() {
        if (tokens[uid]) delete tokens[uid][tokenId];
      },
    };
  }

  function makeDocSnapshot(col, id, raw) {
    return {
      id,
      exists: raw !== undefined,
      data: () => (raw === undefined ? undefined : { ...raw }),
      ref: { id },
    };
  }

  function emitSnapshot(col, docChanges) {
    const cbs = listeners[col];
    if (!cbs) return;
    const docs = Object.entries(data[col] || {}).map(([id, d]) => makeDocSnapshot(col, id, d));
    const snap = {
      docs,
      docChanges: () => docChanges,
    };
    for (const cb of cbs) cb(snap);
  }

  const db = {
    setTokens(uid, tokenMap) {
      tokens[uid] = { ...tokenMap };
    },
    getTokens(uid) {
      return { ...(tokens[uid] || {}) };
    },
    triggerChange(col, type, id, docData) {
      if (type === 'removed') {
        delete data[col][id];
      } else {
        data[col][id] = { ...docData };
      }
      emitSnapshot(col, [{ type, doc: makeDocSnapshot(col, id, docData) }]);
    },
    async runTransaction(fn) {
      const writes = [];
      const tx = {
        async get(docRef) {
          return docRef.get();
        },
        set(docRef, value) {
          writes.push(() => docRef.set(value));
        },
      };
      const res = await fn(tx);
      for (const w of writes) await w();
      return res;
    },
    collection(colName) {
      return {
        doc(id) {
          return {
            id,
            async get() {
              const raw = data[colName]?.[id];
              return makeDocSnapshot(colName, id, raw);
            },
            async set(value) {
              if (!data[colName]) data[colName] = {};
              data[colName][id] = { ...value };
            },
            collection(subName) {
              assert.equal(colName, 'users');
              assert.equal(subName, 'fcm_tokens');
              return {
                limit() {
                  return {
                    async get() {
                      const map = tokens[id] || {};
                      const docs = Object.entries(map).map(([tid, td]) => ({
                        id: tid,
                        exists: true,
                        data: () => ({ ...td }),
                        ref: makeTokenDocRef(id, tid),
                      }));
                      return { docs };
                    },
                  };
                },
              };
            },
          };
        },
        where(field, op, value) {
          return this._query([{ field, op, value }], null);
        },
        _query(filters, maxLimit) {
          const self = {
            where(f, o, v) {
              return db.collection(colName)._query([...filters, { field: f, op: o, value: v }], maxLimit);
            },
            limit(n) {
              return db.collection(colName)._query(filters, n);
            },
            async get() {
              let entries = Object.entries(data[colName] || {}).filter(([, d]) =>
                filters.every((f) => {
                  if (f.op === '==') return d[f.field] === f.value;
                  if (f.op === 'in') return Array.isArray(f.value) && f.value.includes(d[f.field]);
                  return true;
                })
              );
              if (maxLimit != null) entries = entries.slice(0, maxLimit);
              return {
                docs: entries.map(([id, d]) => makeDocSnapshot(colName, id, d)),
              };
            },
          };
          return self;
        },
        onSnapshot(onNext) {
          if (!listeners[colName]) listeners[colName] = new Set();
          listeners[colName].add(onNext);
          const docs = Object.entries(data[colName] || {}).map(([id, d]) =>
            makeDocSnapshot(colName, id, d)
          );
          onNext({ docs, docChanges: () => [] });
          return () => listeners[colName].delete(onNext);
        },
      };
    },
  };

  return db;
}

test('NotificationWorker handles all 10 worker/admin events, anti-replay, deduplication, and invalid token cleanup', async () => {
  const now = new Date('2026-12-11T10:00:00.000Z');
  const db = createInteractiveFirestore({
    users: {
      admin1: { id: 'admin1', name: 'Alice Admin', role: 'admin', status: 'active', isActive: true },
      worker1: { id: 'worker1', name: 'Bob Worker', role: 'worker', status: 'active', isActive: true },
      worker2: { id: 'worker2', name: 'Cara Worker', role: 'worker', status: 'active', isActive: true },
      pendingOld: {
        id: 'pendingOld',
        name: 'Old Pending',
        role: 'worker',
        status: 'pending',
        isActive: false,
        createdAt: new Date('2026-12-01T10:00:00.000Z'),
      },
      inactive1: { id: 'inactive1', name: 'Inactive', role: 'worker', status: 'inactive', isActive: false },
    },
    tasks: {
      // Historical task already present at startup -> must NOT replay on initial snapshot
      oldTask: {
        id: 'oldTask',
        title: 'Old Task',
        status: 'completed',
        assignedWorkerIds: ['worker1'],
        createdAt: new Date('2026-12-01T10:00:00.000Z'),
      },
    },
    products: {
      p1: { id: 'p1', name: 'Steel Bolts', quantity: 20, minStockLevel: 10 },
      pAlreadyLow: { id: 'pAlreadyLow', name: 'Tape', quantity: 2, minStockLevel: 5 },
    },
    conversations: {
      admin1_worker1: {
        id: 'admin1_worker1',
        adminId: 'admin1',
        workerId: 'worker1',
        lastMessage: 'Old msg',
        lastSenderId: 'admin1',
        lastMessageAt: new Date('2026-12-01T10:00:00.000Z'),
      },
    },
  });

  // Multi-device for worker1 (one dead token to be cleaned up automatically) + worker2 + admin1
  db.setTokens('worker1', {
    tok_phone: { token: 'token_worker1_phone_valid_12345' },
    tok_dead: { token: 'token_worker1_stale_dead_12345' },
  });
  db.setTokens('worker2', {
    tok_w2: { token: 'token_worker2_phone_valid_12345' },
  });
  db.setTokens('admin1', {
    tok_admin: { token: 'token_admin1_phone_valid_123456' },
  });
  db.setTokens('inactive1', {
    tok_inact: { token: 'token_inactive_never_send_12345' },
  });

  const sentPayloads = [];
  const messaging = {
    async sendEachForMulticast(payload) {
      sentPayloads.push(payload);
      return {
        responses: payload.tokens.map((tok) =>
          tok === 'token_worker1_stale_dead_12345'
            ? { success: false, error: { code: 'messaging/registration-token-not-registered' } }
            : { success: true }
        ),
      };
    },
  };

  const worker = new NotificationWorker({
    db,
    messaging,
    nowProvider: () => now,
  });
  worker.start();

  // Initial snapshot must send ZERO notifications (no historical replay)
  assert.equal(sentPayloads.length, 0);

  // 1. Worker: New task assignment (multi-worker & invalid token cleanup)
  db.triggerChange('tasks', 'added', 't_new', {
    id: 't_new',
    title: 'Unload Dock 1',
    status: 'pending',
    assignedWorkerIds: ['worker1', 'inactive1'],
    dueDate: new Date('2026-12-11T12:00:00.000Z'), // 2h ahead -> approaching deadline too!
    createdAt: now,
  });
  await new Promise((r) => setTimeout(r, 15));

  assert.equal(sentPayloads.length, 1);
  assert.equal(sentPayloads[0].data.type, 'task_assigned');
  assert.equal(sentPayloads[0].data.screen, 'task');
  assert.equal(sentPayloads[0].data.taskId, 't_new');
  // Must NOT include inactive1's token
  assert.deepEqual(sentPayloads[0].tokens, [
    'token_worker1_phone_valid_12345',
    'token_worker1_stale_dead_12345',
  ]);
  // Stale dead token was automatically deleted!
  assert.equal(db.getTokens('worker1').tok_dead, undefined);

  // 2. Worker: Task reassignment (worker2 added)
  db.triggerChange('tasks', 'modified', 't_new', {
    id: 't_new',
    title: 'Unload Dock 1',
    status: 'inProgress',
    assignedWorkerIds: ['worker1', 'worker2'],
    dueDate: new Date('2026-12-11T12:00:00.000Z'),
    updatedAt: new Date('2026-12-11T10:01:00.000Z'),
  });
  await new Promise((r) => setTimeout(r, 15));
  assert.equal(sentPayloads.at(-1).data.type, 'task_reassigned');
  assert.deepEqual(sentPayloads.at(-1).tokens, ['token_worker2_phone_valid_12345']);

  // 3. Worker: New admin message + 4. Admin: Incoming worker message
  db.triggerChange('conversations', 'modified', 'admin1_worker1', {
    id: 'admin1_worker1',
    adminId: 'admin1',
    workerId: 'worker1',
    lastMessage: 'Start bay 2',
    lastSenderId: 'admin1',
    lastMessageAt: new Date('2026-12-11T10:02:00.000Z'),
  });
  await new Promise((r) => setTimeout(r, 15));
  assert.equal(sentPayloads.at(-1).data.screen, 'chat');
  assert.deepEqual(sentPayloads.at(-1).tokens, ['token_worker1_phone_valid_12345']);

  db.triggerChange('conversations', 'modified', 'admin1_worker1', {
    id: 'admin1_worker1',
    adminId: 'admin1',
    workerId: 'worker1',
    lastMessage: 'On it!',
    lastSenderId: 'worker1',
    lastMessageAt: new Date('2026-12-11T10:03:00.000Z'),
  });
  await new Promise((r) => setTimeout(r, 15));
  assert.equal(sentPayloads.at(-1).data.screen, 'chat');
  assert.deepEqual(sentPayloads.at(-1).tokens, ['token_admin1_phone_valid_123456']);

  // 5. Admin: New worker registration + 6. Worker: Account approval
  db.triggerChange('users', 'added', 'workerNew', {
    id: 'workerNew',
    name: 'Dev Worker',
    role: 'worker',
    status: 'pending',
    isActive: false,
    createdAt: now,
  });
  await new Promise((r) => setTimeout(r, 15));
  assert.equal(sentPayloads.at(-1).data.type, 'worker_registered');
  assert.equal(sentPayloads.at(-1).data.screen, 'workers');

  db.setTokens('workerNew', { tok_new: { token: 'token_workerNew_valid_12345678' } });
  db.triggerChange('users', 'modified', 'workerNew', {
    id: 'workerNew',
    name: 'Dev Worker',
    role: 'worker',
    status: 'active',
    isActive: true,
    approvedAt: new Date('2026-12-11T10:04:00.000Z'),
  });
  await new Promise((r) => setTimeout(r, 15));
  assert.equal(sentPayloads.at(-1).data.type, 'account_approved');
  assert.deepEqual(sentPayloads.at(-1).tokens, ['token_workerNew_valid_12345678']);

  // 7. Admin: Low-stock threshold crossing ONLY (already low does NOT re-fire)
  db.triggerChange('products', 'modified', 'pAlreadyLow', {
    id: 'pAlreadyLow',
    name: 'Tape',
    quantity: 1,
    minStockLevel: 5,
    updatedAt: now,
  });
  await new Promise((r) => setTimeout(r, 15));
  assert.notEqual(sentPayloads.at(-1).data.type, 'low_stock');

  db.triggerChange('products', 'modified', 'p1', {
    id: 'p1',
    name: 'Steel Bolts',
    quantity: 10,
    minStockLevel: 10,
    updatedAt: now,
  });
  await new Promise((r) => setTimeout(r, 15));
  assert.equal(sentPayloads.at(-1).data.type, 'low_stock');
  assert.equal(sentPayloads.at(-1).data.screen, 'inventory');

  // 8. Admin: Worker task completion
  db.triggerChange('tasks', 'modified', 't_new', {
    id: 't_new',
    title: 'Unload Dock 1',
    status: 'completed',
    assignedWorkerIds: ['worker1', 'worker2'],
    dueDate: new Date('2026-12-11T12:00:00.000Z'),
    completedDate: new Date('2026-12-11T10:05:00.000Z'),
  });
  await new Promise((r) => setTimeout(r, 15));
  assert.equal(sentPayloads.at(-1).data.type, 'task_completed');

  // 9. Approaching deadline + 10. Overdue task scans (with deduplication across runs)
  db.triggerChange('tasks', 'added', 't_soon', {
    id: 't_soon',
    title: 'Urgent Pick',
    status: 'pending',
    assignedWorkerIds: ['worker2'],
    dueDate: new Date('2026-12-11T12:00:00.000Z'),
    createdAt: new Date('2026-12-01T10:00:00.000Z'), // silent on add, caught by deadline scan
  });
  db.triggerChange('tasks', 'added', 't_late', {
    id: 't_late',
    title: 'Late Audit',
    status: 'pending',
    assignedWorkerIds: ['worker1'],
    dueDate: new Date('2026-12-11T09:00:00.000Z'),
    createdAt: new Date('2026-12-01T10:00:00.000Z'),
  });

  const countBeforeScan = sentPayloads.length;
  await worker.runDeadlineAndOverdueScans();
  assert.equal(sentPayloads.length, countBeforeScan + 2);
  const scanTypes = sentPayloads.slice(countBeforeScan).map((p) => p.data.type);
  assert.ok(scanTypes.includes('task_deadline'));
  assert.ok(scanTypes.includes('task_overdue'));

  // Re-running scan must NOT duplicate alerts (deduplicated via notification_dispatch)
  await worker.runDeadlineAndOverdueScans();
  assert.equal(sentPayloads.length, countBeforeScan + 2);

  worker.stop();
});
