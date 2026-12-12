const { HttpError } = require('../middleware/auth');

function toDate(value) {
  if (!value) return null;
  if (value instanceof Date) return Number.isNaN(value.getTime()) ? null : value;
  if (typeof value.toDate === 'function') {
    const d = value.toDate();
    return Number.isNaN(d.getTime()) ? null : d;
  }
  if (typeof value === 'string' || typeof value === 'number') {
    const d = new Date(value);
    return Number.isNaN(d.getTime()) ? null : d;
  }
  return null;
}

function isSameLocalDay(a, b) {
  return (
    a.getFullYear() === b.getFullYear() &&
    a.getMonth() === b.getMonth() &&
    a.getDate() === b.getDate()
  );
}

function normalizeTask(docId, data, now = new Date()) {
  const rawIds = Array.isArray(data.assignedWorkerIds)
    ? data.assignedWorkerIds.filter((v) => typeof v === 'string' && v.trim().length > 0)
    : [];
  const primary =
    typeof data.assignedWorkerId === 'string' && data.assignedWorkerId.trim().length > 0
      ? data.assignedWorkerId.trim()
      : rawIds[0] || '';
  const mergedIds = Array.from(new Set([...rawIds, ...(primary ? [primary] : [])]));

  const status = typeof data.status === 'string' ? data.status : 'pending';
  const dueDate = toDate(data.dueDate);
  const completedDate = toDate(data.completedDate);
  const createdAt = toDate(data.createdAt);
  const updatedAt = toDate(data.updatedAt);
  const isOverdue = Boolean(dueDate && status !== 'completed' && now.getTime() > dueDate.getTime());

  return {
    id: typeof data.id === 'string' && data.id ? data.id : docId,
    title: typeof data.title === 'string' ? data.title : '',
    description: typeof data.description === 'string' ? data.description : '',
    type: typeof data.type === 'string' ? data.type : 'pick',
    priority: typeof data.priority === 'string' ? data.priority : 'medium',
    status,
    progressPercent: typeof data.progressPercent === 'number' ? data.progressPercent : 0,
    assignedWorkerId: primary,
    assignedWorkerIds: mergedIds,
    dueDate: dueDate ? dueDate.toISOString() : null,
    completedDate: completedDate ? completedDate.toISOString() : null,
    createdAt: createdAt ? createdAt.toISOString() : null,
    updatedAt: updatedAt ? updatedAt.toISOString() : null,
    isOverdue,
    _dueDateObj: dueDate,
    _completedDateObj: completedDate,
    _createdAtObj: createdAt,
  };
}

function serializeTask(task) {
  const { _dueDateObj, _completedDateObj, _createdAtObj, ...rest } = task;
  return rest;
}

class WarehouseService {
  constructor(db, nowProvider = () => new Date()) {
    this.db = db;
    this.nowProvider = nowProvider;
  }

  async getDashboard(requestUser) {
    const now = this.nowProvider();

    if (requestUser.role === 'worker') {
      const taskSnap = await this.db
        .collection('tasks')
        .where('assignedWorkerIds', 'array-contains', requestUser.uid)
        .get();
      const tasks = taskSnap.docs.map((d) => normalizeTask(d.id, d.data(), now));
      return {
        role: 'worker',
        generatedAt: now.toISOString(),
        summary: {
          tasks: this._summarizeTasks(tasks, now),
        },
      };
    }

    const [productsSnap, workersSnap, vehiclesSnap, zonesSnap, tasksSnap, presenceSnap] =
      await Promise.all([
        this.db.collection('products').get(),
        this.db.collection('users').where('role', '==', 'worker').get(),
        this.db.collection('vehicles').get(),
        this.db.collection('zones').get(),
        this.db.collection('tasks').get(),
        this.db.collection('worker_presence').get(),
      ]);

    const products = productsSnap.docs.map((d) => d.data() || {});
    const lowStockProducts = products.filter(
      (p) => Number(p.quantity || 0) <= Number(p.minStockLevel || 0)
    );

    const workers = workersSnap.docs.map((d) => d.data() || {});
    const activeWorkers = workers.filter(
      (w) => w.isActive === true && (!w.status || w.status === 'active')
    );
    const pendingWorkers = workers.filter((w) => w.status === 'pending');
    const inactiveWorkers = workers.filter(
      (w) => w.status === 'inactive' || (w.isActive === false && w.status !== 'pending')
    );

    const onlineNow = presenceSnap.docs.filter((d) => {
      const data = d.data() || {};
      if (data.status === 'inactive') return false;
      const ts = toDate(data.lastHeartbeatAt || data.updatedAt);
      return ts && now.getTime() - ts.getTime() < 2 * 60 * 1000;
    }).length;

    const vehicles = vehiclesSnap.docs.map((d) => d.data() || {});
    const zones = zonesSnap.docs.map((d) => d.data() || {});
    const tasks = tasksSnap.docs.map((d) => normalizeTask(d.id, d.data(), now));

    return {
      role: 'admin',
      generatedAt: now.toISOString(),
      summary: {
        products: {
          total: products.length,
          lowStock: lowStockProducts.length,
        },
        workers: {
          active: activeWorkers.length,
          total: workers.length,
          pending: pendingWorkers.length,
          inactive: inactiveWorkers.length,
          onlineNow,
        },
        vehicles: {
          total: vehicles.length,
          available: vehicles.filter((v) => v.status === 'available').length,
          inUse: vehicles.filter((v) => v.status === 'inUse').length,
          maintenance: vehicles.filter((v) => v.status === 'maintenance').length,
        },
        zones: {
          total: zones.length,
          active: zones.filter((z) => z.isActive !== false).length,
        },
        tasks: this._summarizeTasks(tasks, now),
      },
    };
  }

  async getLowStockInventory({ multiplier = 1, limit = 50 } = {}) {
    const snap = await this.db.collection('products').get();
    const items = [];

    for (const doc of snap.docs) {
      const p = doc.data() || {};
      const qty = Number(p.quantity ?? 0);
      const minLevel = Number(p.minStockLevel ?? 0);
      const effectiveThreshold = Math.floor(minLevel * multiplier);
      if (qty <= effectiveThreshold) {
        items.push({
          id: typeof p.id === 'string' && p.id ? p.id : doc.id,
          name: p.name || '',
          sku: p.sku || '',
          category: p.category || '',
          zoneId: p.zoneId || '',
          quantity: qty,
          minStockLevel: minLevel,
          deficit: Math.max(0, minLevel - qty),
          severity: qty <= minLevel ? 'critical' : 'warning',
          updatedAt: toDate(p.updatedAt)?.toISOString() || null,
        });
      }
    }

    items.sort((a, b) => a.quantity - b.quantity || b.deficit - a.deficit);
    const sliced = items.slice(0, limit);

    return {
      generatedAt: this.nowProvider().toISOString(),
      multiplier,
      totalLowStock: items.length,
      count: sliced.length,
      items: sliced,
    };
  }

  async getWorkerPerformance(workerUid) {
    const now = this.nowProvider();
    const userDoc = await this.db.collection('users').doc(workerUid).get();
    if (!userDoc.exists) {
      throw new HttpError(404, 'Worker not found.');
    }

    const u = userDoc.data() || {};
    if (u.role !== 'worker') {
      throw new HttpError(404, 'Worker profile not found.');
    }

    const taskSnap = await this.db
      .collection('tasks')
      .where('assignedWorkerIds', 'array-contains', workerUid)
      .get();

    const tasks = taskSnap.docs
      .map((d) => normalizeTask(d.id, d.data(), now))
      .sort((a, b) => {
        const at = a._createdAtObj ? a._createdAtObj.getTime() : 0;
        const bt = b._createdAtObj ? b._createdAtObj.getTime() : 0;
        return bt - at;
      });

    const summary = this._summarizeTasks(tasks, now);
    const completionRate =
      summary.total > 0 ? Math.round((summary.completed / summary.total) * 1000) / 10 : 0;

    return {
      generatedAt: now.toISOString(),
      worker: {
        id: workerUid,
        name: u.name || '',
        email: u.email || '',
        phone: u.phone || null,
        department: u.department || null,
        status: u.status || (u.isActive ? 'active' : 'inactive'),
        isActive: u.isActive === true,
      },
      metrics: {
        ...summary,
        completionRate,
      },
      tasks: tasks.slice(0, 20).map(serializeTask),
    };
  }

  async getTaskReport({ status, priority, workerId, from, to, limit = 100 } = {}) {
    const now = this.nowProvider();
    let query = this.db.collection('tasks');

    if (status) {
      query = query.where('status', '==', status);
    }
    if (workerId) {
      query = query.where('assignedWorkerIds', 'array-contains', workerId);
    }

    const snap = await query.get();
    let tasks = snap.docs.map((d) => normalizeTask(d.id, d.data(), now));

    if (priority) {
      tasks = tasks.filter((t) => t.priority === priority);
    }
    if (from) {
      tasks = tasks.filter((t) => t._dueDateObj && t._dueDateObj >= from);
    }
    if (to) {
      tasks = tasks.filter((t) => t._dueDateObj && t._dueDateObj <= to);
    }

    tasks.sort((a, b) => {
      const at = a._createdAtObj ? a._createdAtObj.getTime() : 0;
      const bt = b._createdAtObj ? b._createdAtObj.getTime() : 0;
      return bt - at;
    });

    const summary = this._summarizeTasks(tasks, now);
    const completionRate =
      summary.total > 0 ? Math.round((summary.completed / summary.total) * 1000) / 10 : 0;

    const byPriority = {};
    const byType = {};
    for (const t of tasks) {
      byPriority[t.priority] = (byPriority[t.priority] || 0) + 1;
      byType[t.type] = (byType[t.type] || 0) + 1;
    }

    return {
      generatedAt: now.toISOString(),
      filters: {
        status: status || null,
        priority: priority || null,
        workerId: workerId || null,
        from: from ? from.toISOString() : null,
        to: to ? to.toISOString() : null,
        limit,
      },
      summary: {
        ...summary,
        completionRate,
      },
      byPriority,
      byType,
      count: Math.min(tasks.length, limit),
      items: tasks.slice(0, limit).map(serializeTask),
    };
  }

  _summarizeTasks(tasks, now) {
    let pending = 0;
    let inProgress = 0;
    let completed = 0;
    let cancelled = 0;
    let overdue = 0;
    let completedToday = 0;

    for (const t of tasks) {
      if (t.status === 'pending') pending++;
      else if (t.status === 'inProgress') inProgress++;
      else if (t.status === 'completed') {
        completed++;
        if (t._completedDateObj && isSameLocalDay(t._completedDateObj, now)) {
          completedToday++;
        }
      } else if (t.status === 'cancelled') {
        cancelled++;
      }
      if (t.isOverdue) overdue++;
    }

    return {
      total: tasks.length,
      pending,
      inProgress,
      completed,
      cancelled,
      overdue,
      completedToday,
    };
  }
}

module.exports = {
  WarehouseService,
  normalizeTask,
  toDate,
};
