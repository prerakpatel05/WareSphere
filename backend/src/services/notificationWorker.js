const { toDate } = require('./warehouseService');

const INVALID_TOKEN_CODES = new Set([
  'messaging/registration-token-not-registered',
  'messaging/invalid-registration-token',
]);

function extractAssignedWorkerIds(taskData) {
  const raw = Array.isArray(taskData.assignedWorkerIds)
    ? taskData.assignedWorkerIds.filter((v) => typeof v === 'string' && v.trim().length > 0)
    : [];
  const primary =
    typeof taskData.assignedWorkerId === 'string' && taskData.assignedWorkerId.trim().length > 0
      ? taskData.assignedWorkerId.trim()
      : '';
  return Array.from(new Set([...raw, ...(primary ? [primary] : [])]));
}

function toStringData(data) {
  const out = {};
  for (const [k, v] of Object.entries(data || {})) {
    if (v !== undefined && v !== null) {
      out[k] = String(v);
    }
  }
  return out;
}

class NotificationWorker {
  constructor({
    db,
    messaging,
    deadlineScanIntervalMs = 300000,
    deadlineApproachingHours = 4,
    overdueScanIntervalMs = 300000,
    nowProvider = () => new Date(),
    logger = console,
  }) {
    this.db = db;
    this.messaging = messaging;
    this.deadlineScanIntervalMs = deadlineScanIntervalMs;
    this.deadlineApproachingMs = deadlineApproachingHours * 60 * 60 * 1000;
    this.overdueScanIntervalMs = overdueScanIntervalMs;
    this.nowProvider = nowProvider;
    this.logger = logger;

    this.startedAtMs = this.nowProvider().getTime();
    this._unsubs = [];
    this._timers = [];
    this._userCache = new Map();
    this._taskCache = new Map();
    this._productCache = new Map();
    this._convCache = new Map();
    this._initialized = {
      users: false,
      tasks: false,
      products: false,
      conversations: false,
    };
  }

  start() {
    if (!this.db || !this.messaging) return;
    this.startedAtMs = this.nowProvider().getTime();

    this._unsubs.push(
      this.db.collection('users').onSnapshot(
        (snap) => this._handleUsersSnapshot(snap),
        (err) => this.logger.error('[PushWorker] users listener error:', err.message)
      ),
      this.db.collection('tasks').onSnapshot(
        (snap) => this._handleTasksSnapshot(snap),
        (err) => this.logger.error('[PushWorker] tasks listener error:', err.message)
      ),
      this.db.collection('products').onSnapshot(
        (snap) => this._handleProductsSnapshot(snap),
        (err) => this.logger.error('[PushWorker] products listener error:', err.message)
      ),
      this.db.collection('conversations').onSnapshot(
        (snap) => this._handleConversationsSnapshot(snap),
        (err) => this.logger.error('[PushWorker] conversations listener error:', err.message)
      )
    );

    const scanInterval = Math.min(this.deadlineScanIntervalMs, this.overdueScanIntervalMs);
    const timer = setInterval(() => {
      this.runDeadlineAndOverdueScans().catch((err) => {
        this.logger.error('[PushWorker] periodic scan error:', err.message);
      });
    }, scanInterval);
    if (typeof timer.unref === 'function') timer.unref();
    this._timers.push(timer);
  }

  stop() {
    for (const unsub of this._unsubs) {
      try {
        unsub();
      } catch (_) {}
    }
    this._unsubs = [];
    for (const timer of this._timers) {
      clearInterval(timer);
    }
    this._timers = [];
  }

  _isRecentTimestamp(tsValue) {
    const dt = toDate(tsValue);
    if (!dt) return true;
    return dt.getTime() >= this.startedAtMs - 5000;
  }

  async _handleUsersSnapshot(snap) {
    if (!this._initialized.users) {
      for (const doc of snap.docs) {
        this._userCache.set(doc.id, doc.data() || {});
      }
      this._initialized.users = true;
      return;
    }

    for (const change of snap.docChanges()) {
      const uid = change.doc.id;
      const after = change.doc.data() || {};
      const before = this._userCache.get(uid);

      if (change.type === 'removed') {
        this._userCache.delete(uid);
        continue;
      }
      this._userCache.set(uid, after);

      if (
        change.type === 'added' &&
        after.role === 'worker' &&
        after.status === 'pending' &&
        this._isRecentTimestamp(after.createdAt)
      ) {
        const tsMs = toDate(after.createdAt)?.getTime() || this.nowProvider().getTime();
        await this.notifyActiveAdmins({
          title: 'New Worker Registration',
          body: `${after.name || 'A new worker'} is awaiting approval.`,
          data: { screen: 'workers', workerUid: uid, type: 'worker_registered' },
          eventKey: `worker_registered_${uid}_${tsMs}`,
        });
      } else if (
        change.type === 'modified' &&
        before &&
        after.role === 'worker' &&
        after.status === 'active' &&
        after.isActive === true &&
        (before.status !== 'active' || before.isActive !== true)
      ) {
        const tsMs =
          toDate(after.approvedAt || after.updatedAt)?.getTime() ||
          this.nowProvider().getTime();
        await this.notifyVerifiedUsers([uid], {
          requiredRole: 'worker',
          title: 'Account Approved',
          body: 'Your WareSphere worker account is now active.',
          data: { screen: 'dashboard', type: 'account_approved' },
          eventKey: `account_approved_${uid}_${tsMs}`,
        });
      }
    }
  }

  async _handleTasksSnapshot(snap) {
    if (!this._initialized.tasks) {
      for (const doc of snap.docs) {
        this._taskCache.set(doc.id, doc.data() || {});
      }
      this._initialized.tasks = true;
      return;
    }

    for (const change of snap.docChanges()) {
      const taskId = change.doc.id;
      const after = change.doc.data() || {};
      const before = this._taskCache.get(taskId);

      if (change.type === 'removed') {
        this._taskCache.delete(taskId);
        continue;
      }
      this._taskCache.set(taskId, after);

      const titleText = after.title || 'Warehouse Task';
      const afterWorkers = extractAssignedWorkerIds(after);

      if (change.type === 'added' && this._isRecentTimestamp(after.createdAt)) {
        if (afterWorkers.length > 0) {
          const tsMs = toDate(after.createdAt)?.getTime() || this.nowProvider().getTime();
          await this.notifyVerifiedUsers(afterWorkers, {
            requiredRole: 'worker',
            title: 'New Task Assigned',
            body: titleText,
            data: { screen: 'task', taskId, type: 'task_assigned' },
            eventKey: `task_assigned_${taskId}_${tsMs}`,
          });
        }
        continue;
      }

      if (change.type === 'modified' && before) {
        const beforeWorkers = extractAssignedWorkerIds(before);
        const newlyAssigned = afterWorkers.filter((uid) => !beforeWorkers.includes(uid));
        if (newlyAssigned.length > 0) {
          const tsMs = toDate(after.updatedAt)?.getTime() || this.nowProvider().getTime();
          await this.notifyVerifiedUsers(newlyAssigned, {
            requiredRole: 'worker',
            title: 'Task Reassigned to You',
            body: titleText,
            data: { screen: 'task', taskId, type: 'task_reassigned' },
            eventKey: `task_reassigned_${taskId}_${tsMs}_${newlyAssigned.sort().join('_')}`,
          });
        }

        if (before.status !== 'completed' && after.status === 'completed') {
          const tsMs =
            toDate(after.completedDate || after.updatedAt)?.getTime() ||
            this.nowProvider().getTime();
          await this.notifyActiveAdmins({
            title: 'Task Completed',
            body: `"${titleText}" was completed.`,
            data: { screen: 'task', taskId, type: 'task_completed' },
            eventKey: `task_completed_${taskId}_${tsMs}`,
          });
        }
      }
    }
  }

  async _handleProductsSnapshot(snap) {
    if (!this._initialized.products) {
      for (const doc of snap.docs) {
        this._productCache.set(doc.id, doc.data() || {});
      }
      this._initialized.products = true;
      return;
    }

    for (const change of snap.docChanges()) {
      const productId = change.doc.id;
      const after = change.doc.data() || {};
      const before = this._productCache.get(productId);

      if (change.type === 'removed') {
        this._productCache.delete(productId);
        continue;
      }
      this._productCache.set(productId, after);

      const afterQty = Number(after.quantity ?? 0);
      const afterMin = Number(after.minStockLevel ?? 0);
      const label = after.name || after.sku || productId;

      if (change.type === 'added' && this._isRecentTimestamp(after.createdAt)) {
        if (afterQty <= afterMin) {
          const tsMs = toDate(after.createdAt)?.getTime() || this.nowProvider().getTime();
          await this.notifyActiveAdmins({
            title: 'Low Stock Alert',
            body: `${label} is at ${afterQty} (min ${afterMin}).`,
            data: { screen: 'inventory', productId, type: 'low_stock' },
            eventKey: `low_stock_new_${productId}_${tsMs}`,
          });
        }
      } else if (change.type === 'modified' && before) {
        const beforeQty = Number(before.quantity ?? 0);
        const beforeMin = Number(before.minStockLevel ?? 0);
        // Only notify when crossing from above minimum threshold to at/below threshold.
        if (beforeQty > beforeMin && afterQty <= afterMin) {
          const tsMs = toDate(after.updatedAt)?.getTime() || this.nowProvider().getTime();
          await this.notifyActiveAdmins({
            title: 'Low Stock Threshold Crossed',
            body: `${label} dropped to ${afterQty} (min ${afterMin}).`,
            data: { screen: 'inventory', productId, type: 'low_stock' },
            eventKey: `low_stock_${productId}_${tsMs}`,
          });
        }
      }
    }
  }

  async _handleConversationsSnapshot(snap) {
    if (!this._initialized.conversations) {
      for (const doc of snap.docs) {
        this._convCache.set(doc.id, doc.data() || {});
      }
      this._initialized.conversations = true;
      return;
    }

    for (const change of snap.docChanges()) {
      const convId = change.doc.id;
      const after = change.doc.data() || {};
      const before = this._convCache.get(convId);

      if (change.type === 'removed') {
        this._convCache.delete(convId);
        continue;
      }
      this._convCache.set(convId, after);

      const lastMessage = typeof after.lastMessage === 'string' ? after.lastMessage.trim() : '';
      const lastSenderId = typeof after.lastSenderId === 'string' ? after.lastSenderId : '';
      if (!lastMessage || !lastSenderId) continue;

      const afterMsgMs = toDate(after.lastMessageAt)?.getTime() || 0;
      const beforeMsgMs = before ? toDate(before.lastMessageAt)?.getTime() || 0 : 0;

      if (change.type === 'added' && !this._isRecentTimestamp(after.lastMessageAt)) {
        continue;
      }
      if (change.type === 'modified' && afterMsgMs === beforeMsgMs && before.lastMessage === after.lastMessage) {
        continue;
      }

      const eventTs = afterMsgMs || this.nowProvider().getTime();
      if (lastSenderId === after.adminId && after.workerId) {
        const senderDoc = this._userCache.get(after.adminId);
        await this.notifyVerifiedUsers([after.workerId], {
          requiredRole: 'worker',
          title: `Message from ${senderDoc?.name || 'Admin'}`,
          body: lastMessage,
          data: {
            screen: 'chat',
            conversationId: convId,
            partnerId: after.adminId,
            partnerName: senderDoc?.name || 'Admin',
            type: 'chat_message',
          },
          eventKey: `chat_${convId}_${eventTs}_${after.workerId}`,
        });
      } else if (lastSenderId === after.workerId && after.adminId) {
        const senderDoc = this._userCache.get(after.workerId);
        await this.notifyVerifiedUsers([after.adminId], {
          requiredRole: 'admin',
          title: `Message from ${senderDoc?.name || 'Worker'}`,
          body: lastMessage,
          data: {
            screen: 'chat',
            conversationId: convId,
            partnerId: after.workerId,
            partnerName: senderDoc?.name || 'Worker',
            type: 'chat_message',
          },
          eventKey: `chat_${convId}_${eventTs}_${after.adminId}`,
        });
      }
    }
  }

  async runDeadlineAndOverdueScans() {
    if (!this.db || !this.messaging) return;
    const now = this.nowProvider();
    const snap = await this.db
      .collection('tasks')
      .where('status', 'in', ['pending', 'inProgress'])
      .limit(200)
      .get();

    for (const doc of snap.docs) {
      const task = doc.data() || {};
      const taskId = doc.id;
      const dueDate = toDate(task.dueDate);
      if (!dueDate) continue;

      const diffMs = dueDate.getTime() - now.getTime();
      const titleText = task.title || 'Warehouse Task';
      const workers = extractAssignedWorkerIds(task);

      if (diffMs > 0 && diffMs <= this.deadlineApproachingMs && workers.length > 0) {
        for (const workerUid of workers) {
          await this.notifyVerifiedUsers([workerUid], {
            requiredRole: 'worker',
            title: 'Task Deadline Approaching',
            body: `"${titleText}" is due soon.`,
            data: { screen: 'task', taskId, type: 'task_deadline' },
            eventKey: `deadline_${taskId}_${workerUid}_${dueDate.getTime()}`,
          });
        }
      } else if (diffMs <= 0) {
        await this.notifyActiveAdmins({
          title: 'Overdue Task',
          body: `"${titleText}" is past its deadline.`,
          data: { screen: 'task', taskId, type: 'task_overdue' },
          eventKey: `overdue_${taskId}_${dueDate.getTime()}`,
        });
      }
    }
  }

  async notifyActiveAdmins({ title, body, data, eventKey }) {
    const adminSnap = await this.db
      .collection('users')
      .where('role', '==', 'admin')
      .where('isActive', '==', true)
      .get();

    const adminUids = adminSnap.docs
      .filter((d) => {
        const u = d.data() || {};
        return !u.status || u.status === 'active';
      })
      .map((d) => d.id);

    if (adminUids.length === 0) return { sentCount: 0 };
    return this.notifyVerifiedUsers(adminUids, {
      requiredRole: 'admin',
      title,
      body,
      data,
      eventKey,
    });
  }

  async notifyVerifiedUsers(recipientUids, { requiredRole, title, body, data, eventKey }) {
    const uniqueUids = Array.from(
      new Set((recipientUids || []).filter((id) => typeof id === 'string' && id.trim().length > 0))
    );
    if (uniqueUids.length === 0) return { sentCount: 0 };

    const tokenEntries = [];
    for (const uid of uniqueUids) {
      const userSnap = await this.db.collection('users').doc(uid).get();
      if (!userSnap.exists) continue;
      const u = userSnap.data() || {};
      const statusOk = !u.status || u.status === 'active';
      if (u.isActive !== true || !statusOk || u.role !== requiredRole) {
        continue;
      }

      const tokenSnap = await this.db
        .collection('users')
        .doc(uid)
        .collection('fcm_tokens')
        .limit(20)
        .get();

      for (const td of tokenSnap.docs) {
        const tokenVal = td.data()?.token;
        if (typeof tokenVal === 'string' && tokenVal.length >= 20) {
          tokenEntries.push({ token: tokenVal, ref: td.ref });
        }
      }
    }

    if (tokenEntries.length === 0) return { sentCount: 0 };

    const claimed = await this._claimDispatchKey(eventKey);
    if (!claimed) return { sentCount: 0, deduplicated: true };

    const uniqueTokens = [];
    const refsByToken = new Map();
    for (const entry of tokenEntries) {
      if (!refsByToken.has(entry.token)) {
        refsByToken.set(entry.token, []);
        uniqueTokens.push(entry.token);
      }
      refsByToken.get(entry.token).push(entry.ref);
    }

    const result = await this.messaging.sendEachForMulticast({
      tokens: uniqueTokens,
      notification: { title, body },
      data: toStringData(data),
      android: {
        priority: 'high',
        notification: {
          channelId: 'waresphere_alerts',
          sound: 'default',
          icon: '@mipmap/launcher_icon',
        },
      },
    });

    let sentCount = 0;
    const deletePromises = [];
    if (result && Array.isArray(result.responses)) {
      result.responses.forEach((resp, idx) => {
        if (resp.success) {
          sentCount++;
        } else if (resp.error && INVALID_TOKEN_CODES.has(resp.error.code)) {
          const badToken = uniqueTokens[idx];
          for (const ref of refsByToken.get(badToken) || []) {
            deletePromises.push(ref.delete().catch(() => {}));
          }
        }
      });
    }
    if (deletePromises.length > 0) {
      await Promise.all(deletePromises);
    }
    return { sentCount };
  }

  async _claimDispatchKey(eventKey) {
    if (!eventKey) return true;
    const docRef = this.db.collection('notification_dispatch').doc(eventKey);
    return this.db.runTransaction(async (tx) => {
      const snap = await tx.get(docRef);
      if (snap.exists) return false;
      tx.set(docRef, {
        eventKey,
        dispatchedAt: this.nowProvider().toISOString(),
      });
      return true;
    });
  }
}

module.exports = { NotificationWorker };
