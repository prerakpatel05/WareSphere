import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:waresphere/models/product.dart';
import 'package:waresphere/models/inbound_order.dart';
import 'package:waresphere/models/outbound_order.dart';
import 'package:waresphere/models/zone.dart';
import 'package:waresphere/models/worker.dart';
import 'package:waresphere/models/vehicle.dart';
import 'package:waresphere/models/notification_model.dart';
import 'package:waresphere/models/activity_log.dart';
import 'package:waresphere/utils/constants.dart';
import 'package:waresphere/utils/helpers.dart';

/// Singleton local-persistence service for WareSphere operational data
/// (tasks, inventory, zones, workers, vehicles, notifications, activity logs).
class DataService {
  static DataService? _instance;
  static DataService get instance => _instance ??= DataService._();
  DataService._();

  SharedPreferences? _prefs;

  // ─── Initialise ────────────────────────────────────────────────────────────

  Future<void> initialize() async {
    _prefs = await SharedPreferences.getInstance();
    await _purgeLegacyLocalData();
    await _initializeMockData();
  }

  /// Removes legacy local-auth and old SharedPreferences inventory/zone keys
  /// now that auth, tasks, inventory, and zones live in Firestore.
  Future<void> _purgeLegacyLocalData() async {
    await _prefs!.remove('current_user');
    await _prefs!.remove('users');
    await _prefs!.remove(AppConstants.keyProducts);
    await _prefs!.remove(AppConstants.keyZones);
    for (final key in _prefs!.getKeys().toList()) {
      if (key.startsWith('pw_')) {
        await _prefs!.remove(key);
      }
    }
  }

  // â”€â”€â”€ Products â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€

  Future<List<Product>> getProducts() async {
    final list = _prefs!.getStringList(AppConstants.keyProducts) ?? [];
    return list.map((j) => Product.fromJson(jsonDecode(j))).toList();
  }

  Future<void> saveProducts(List<Product> products) async {
    await _prefs!.setStringList(
      AppConstants.keyProducts,
      products.map((p) => jsonEncode(p.toJson())).toList(),
    );
  }

  Future<void> addProduct(Product product) async {
    final products = await getProducts();
    products.add(product);
    await saveProducts(products);
  }

  Future<void> updateProduct(Product updated) async {
    final products = await getProducts();
    final idx = products.indexWhere((p) => p.id == updated.id);
    if (idx != -1) {
      products[idx] = updated;
      await saveProducts(products);
    }
  }

  Future<void> deleteProduct(String productId) async {
    final products = await getProducts();
    products.removeWhere((p) => p.id == productId);
    await saveProducts(products);
  }

  // â”€â”€â”€ Inbound Orders â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€

  Future<List<InboundOrder>> getInboundOrders() async {
    final list = _prefs!.getStringList(AppConstants.keyInboundOrders) ?? [];
    return list.map((j) => InboundOrder.fromJson(jsonDecode(j))).toList();
  }

  Future<void> saveInboundOrders(List<InboundOrder> orders) async {
    await _prefs!.setStringList(
      AppConstants.keyInboundOrders,
      orders.map((o) => jsonEncode(o.toJson())).toList(),
    );
  }

  // â”€â”€â”€ Outbound Orders â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€

  Future<List<OutboundOrder>> getOutboundOrders() async {
    final list = _prefs!.getStringList(AppConstants.keyOutboundOrders) ?? [];
    return list.map((j) => OutboundOrder.fromJson(jsonDecode(j))).toList();
  }

  Future<void> saveOutboundOrders(List<OutboundOrder> orders) async {
    await _prefs!.setStringList(
      AppConstants.keyOutboundOrders,
      orders.map((o) => jsonEncode(o.toJson())).toList(),
    );
  }

  // â”€â”€â”€ Zones â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€

  Future<List<Zone>> getZones() async {
    final list = _prefs!.getStringList(AppConstants.keyZones) ?? [];
    return list.map((j) => Zone.fromJson(jsonDecode(j))).toList();
  }

  Future<void> saveZones(List<Zone> zones) async {
    await _prefs!.setStringList(
      AppConstants.keyZones,
      zones.map((z) => jsonEncode(z.toJson())).toList(),
    );
  }

  // â”€â”€â”€ Workers â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€

  Future<List<Worker>> getWorkers() async {
    final list = _prefs!.getStringList(AppConstants.keyWorkers) ?? [];
    return list.map((j) => Worker.fromJson(jsonDecode(j))).toList();
  }

  Future<void> saveWorkers(List<Worker> workers) async {
    await _prefs!.setStringList(
      AppConstants.keyWorkers,
      workers.map((w) => jsonEncode(w.toJson())).toList(),
    );
  }

  Future<void> updateWorker(Worker updated) async {
    final workers = await getWorkers();
    final idx = workers.indexWhere((w) => w.id == updated.id);
    if (idx != -1) {
      workers[idx] = updated;
      await saveWorkers(workers);
    }
  }

  // â”€â”€â”€ Vehicles â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€

  Future<List<Vehicle>> getVehicles() async {
    final list = _prefs!.getStringList(AppConstants.keyVehicles) ?? [];
    return list.map((j) => Vehicle.fromJson(jsonDecode(j))).toList();
  }

  Future<void> saveVehicles(List<Vehicle> vehicles) async {
    await _prefs!.setStringList(
      AppConstants.keyVehicles,
      vehicles.map((v) => jsonEncode(v.toJson())).toList(),
    );
  }

  Future<void> addVehicle(Vehicle vehicle) async {
    final vehicles = await getVehicles();
    vehicles.add(vehicle);
    await saveVehicles(vehicles);
  }

  Future<void> updateVehicle(Vehicle updated) async {
    final vehicles = await getVehicles();
    final idx = vehicles.indexWhere((v) => v.id == updated.id);
    if (idx != -1) {
      vehicles[idx] = updated;
      await saveVehicles(vehicles);
    }
  }

  Future<void> deleteVehicle(String vehicleId) async {
    final vehicles = await getVehicles();
    vehicles.removeWhere((v) => v.id == vehicleId);
    await saveVehicles(vehicles);
  }

  // â”€â”€â”€ Tasks â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€

  Future<List<Task>> getTasks() async {
    final list = _prefs!.getStringList(AppConstants.keyTasks) ?? [];
    return list.map((j) => Task.fromJson(jsonDecode(j))).toList();
  }

  Future<void> saveTasks(List<Task> tasks) async {
    await _prefs!.setStringList(
      AppConstants.keyTasks,
      tasks.map((t) => jsonEncode(t.toJson())).toList(),
    );
  }

  Future<void> addTask(Task task) async {
    final tasks = await getTasks();
    tasks.add(task);
    await saveTasks(tasks);
  }

  Future<void> updateTask(Task updated) async {
    final tasks = await getTasks();
    final idx = tasks.indexWhere((t) => t.id == updated.id);
    if (idx != -1) {
      tasks[idx] = updated;
      await saveTasks(tasks);
    }
  }

  Future<void> deleteTask(String taskId) async {
    final tasks = await getTasks();
    tasks.removeWhere((t) => t.id == taskId);
    await saveTasks(tasks);
  }

  Future<List<Task>> getTasksForWorker(String workerId) async {
    final tasks = await getTasks();
    return tasks
        .where((t) =>
            t.assignedWorkerId == workerId ||
            t.assignedWorkerIds.contains(workerId))
        .toList();
  }

  // â”€â”€â”€ Notifications â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€

  Future<List<AppNotification>> getNotifications() async {
    final list = _prefs!.getStringList(AppConstants.keyNotifications) ?? [];
    return list
        .map((j) => AppNotification.fromJson(jsonDecode(j)))
        .toList()
      ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
  }

  Future<List<AppNotification>> getNotificationsForUser(String userId) async {
    final all = await getNotifications();
    return all
        .where((n) => n.targetUserId == userId || n.targetUserId.isEmpty)
        .toList();
  }

  Future<void> saveNotifications(List<AppNotification> notifications) async {
    await _prefs!.setStringList(
      AppConstants.keyNotifications,
      notifications.map((n) => jsonEncode(n.toJson())).toList(),
    );
  }

  Future<void> addNotification(AppNotification notification) async {
    final notifications = await getNotifications();
    notifications.insert(0, notification);
    await saveNotifications(notifications);
  }

  Future<void> markNotificationRead(String notificationId) async {
    final notifications = await getNotifications();
    final idx = notifications.indexWhere((n) => n.id == notificationId);
    if (idx != -1) {
      notifications[idx] = notifications[idx].copyWith(isRead: true);
      await saveNotifications(notifications);
    }
  }

  Future<void> markAllNotificationsRead(String userId) async {
    final notifications = await getNotifications();
    final updated = notifications.map((n) {
      if (n.targetUserId == userId || n.targetUserId.isEmpty) {
        return n.copyWith(isRead: true);
      }
      return n;
    }).toList();
    await saveNotifications(updated);
  }

  // â”€â”€â”€ Activity Logs â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€

  Future<List<ActivityLog>> getActivityLogs() async {
    final list = _prefs!.getStringList(AppConstants.keyActivityLogs) ?? [];
    return list
        .map((j) => ActivityLog.fromJson(jsonDecode(j)))
        .toList()
      ..sort((a, b) => b.timestamp.compareTo(a.timestamp));
  }

  Future<void> saveActivityLogs(List<ActivityLog> logs) async {
    await _prefs!.setStringList(
      AppConstants.keyActivityLogs,
      logs.map((l) => jsonEncode(l.toJson())).toList(),
    );
  }

  Future<void> addActivityLog(ActivityLog log) async {
    final logs = await getActivityLogs();
    logs.insert(0, log);
    // Keep max 500 logs
    if (logs.length > 500) logs.removeRange(500, logs.length);
    await saveActivityLogs(logs);
  }

  // â”€â”€â”€ Mock Data â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€

  Future<void> _initializeMockData() async {
    final alreadySeeded = _prefs!.getBool(AppConstants.keyMockSeeded) ?? false;
    if (!alreadySeeded) {
      await _createMockData();
      await _prefs!.setBool(AppConstants.keyMockSeeded, true);
    }
  }

  Future<void> _createMockData() async {
    final now = DateTime.now();

    // Workers
    final workers = [
      Worker(id: 'worker1', name: 'John Smith', email: 'john@warehouse.com', phone: '98765-00101', role: WorkerRole.picker, status: WorkerStatus.available, skills: ['Picking', 'Inventory'], performanceRating: 4.2, tasksCompleted: 127, hireDate: now.subtract(const Duration(days: 365)), createdAt: now.subtract(const Duration(days: 365))),
      Worker(id: 'worker2', name: 'Sarah Johnson', email: 'sarah@warehouse.com', phone: '98765-00102', role: WorkerRole.forkliftOperator, status: WorkerStatus.busy, skills: ['Forklift', 'Loading'], performanceRating: 4.7, tasksCompleted: 89, hireDate: now.subtract(const Duration(days: 200)), createdAt: now.subtract(const Duration(days: 200))),
      Worker(id: 'worker3', name: 'Mike Davis', email: 'mike@warehouse.com', phone: '98765-00103', role: WorkerRole.packer, status: WorkerStatus.available, skills: ['Packing', 'Quality Check'], performanceRating: 4.0, tasksCompleted: 95, hireDate: now.subtract(const Duration(days: 150)), createdAt: now.subtract(const Duration(days: 150))),
    ];
    await saveWorkers(workers);

    // Vehicles
    final vehicles = [
      Vehicle(id: 'veh1', name: 'Forklift #1', registrationNumber: 'FL-001', type: VehicleType.forklift, status: VehicleStatus.available, capacity: 2000, lastMaintenance: now.subtract(const Duration(days: 30)), nextMaintenanceDue: now.add(const Duration(days: 60)), fuelLevel: 85, createdAt: now),
      Vehicle(id: 'veh2', name: 'Delivery Truck', registrationNumber: 'TR-002', type: VehicleType.truck, status: VehicleStatus.inUse, capacity: 5000, lastMaintenance: now.subtract(const Duration(days: 15)), nextMaintenanceDue: now.add(const Duration(days: 75)), fuelLevel: 60, createdAt: now),
      Vehicle(id: 'veh3', name: 'Pallet Jack #1', registrationNumber: 'PJ-003', type: VehicleType.dolly, status: VehicleStatus.available, capacity: 1000, lastMaintenance: now.subtract(const Duration(days: 7)), nextMaintenanceDue: now.add(const Duration(days: 23)), fuelLevel: 100, createdAt: now),
    ];
    await saveVehicles(vehicles);

    // Tasks
    final tasks = [
      Task(id: 'task1', title: 'Pick Order #1001', description: 'Pick 5 units of Laptop Computer for customer order from Zone A. Verify batch number before picking.', type: TaskType.pick, priority: TaskPriority.high, status: TaskStatus.inProgress, assignedWorkerId: 'worker1', assignedWorkerIds: ['worker1'], dueDate: now.add(const Duration(hours: 2)), createdAt: now.subtract(const Duration(hours: 1)), createdByUserId: 'admin1', progressPercent: 40, comments: [
        TaskComment(id: 'cmt1', authorId: 'admin1', authorName: 'Raj Sharma', message: 'Please prioritise - customer is waiting.', createdAt: now.subtract(const Duration(minutes: 45))),
        TaskComment(id: 'cmt2', authorId: 'worker1', authorName: 'John Smith', message: 'On it! Already picked 2 units.', createdAt: now.subtract(const Duration(minutes: 30))),
      ]),
      Task(id: 'task2', title: 'Load Truck TR-002', description: 'Load outbound shipment of 20 boxes of Printer Paper. Ensure proper securing.', type: TaskType.load, priority: TaskPriority.medium, status: TaskStatus.pending, assignedWorkerId: 'worker2', assignedWorkerIds: ['worker2'], dueDate: now.add(const Duration(hours: 4)), createdAt: now, createdByUserId: 'admin1', progressPercent: 0),
      Task(id: 'task3', title: 'Pack Order #1005', description: 'Pack 10 units of Wireless Mouse for dispatch. Use bubble wrap for protection.', type: TaskType.pack, priority: TaskPriority.low, status: TaskStatus.pending, assignedWorkerId: 'worker3', assignedWorkerIds: ['worker3'], dueDate: now.add(const Duration(hours: 6)), createdAt: now, createdByUserId: 'admin1', progressPercent: 0),
      Task(id: 'task4', title: 'Inventory Audit - Zone B', description: 'Perform physical count of all items in Storage Zone B and update records.', type: TaskType.audit, priority: TaskPriority.medium, status: TaskStatus.completed, assignedWorkerId: 'worker1', assignedWorkerIds: ['worker1', 'worker3'], dueDate: now.subtract(const Duration(hours: 2)), completedDate: now.subtract(const Duration(hours: 1)), createdAt: now.subtract(const Duration(days: 1)), createdByUserId: 'admin1', progressPercent: 100),
      Task(id: 'task5', title: 'Forklift Maintenance Check', description: 'Inspect FL-001 for hydraulic fluid levels, tyre pressure, and safety systems.', type: TaskType.maintenance, priority: TaskPriority.urgent, status: TaskStatus.pending, assignedWorkerId: 'worker2', assignedWorkerIds: ['worker2'], dueDate: now.add(const Duration(minutes: 30)), createdAt: now.subtract(const Duration(hours: 2)), createdByUserId: 'admin1', progressPercent: 0),
    ];
    await saveTasks(tasks);

    // Notifications
    final notifications = [
      AppNotification(id: 'notif1', title: 'New Task Assigned', body: 'You have been assigned: Pick Order #1001', type: NotificationType.taskAssigned, createdAt: now.subtract(const Duration(hours: 1)), targetUserId: 'worker1', relatedEntityId: 'task1', relatedEntityType: 'task'),
      AppNotification(id: 'notif2', title: 'Low Stock Alert', body: 'Office Chair is below minimum stock level (8 remaining)', type: NotificationType.lowStock, createdAt: now.subtract(const Duration(minutes: 30)), targetUserId: '', relatedEntityId: 'prod2', relatedEntityType: 'inventory'),
      AppNotification(id: 'notif3', title: 'New Task Assigned', body: 'You have been assigned: Load Truck TR-002', type: NotificationType.taskAssigned, createdAt: now, targetUserId: 'worker2', relatedEntityId: 'task2', relatedEntityType: 'task'),
      AppNotification(id: 'notif4', title: 'Urgent: Deadline Soon', body: 'Forklift Maintenance Check is due in 30 minutes!', type: NotificationType.taskDeadline, createdAt: now, targetUserId: 'worker2', relatedEntityId: 'task5', relatedEntityType: 'task'),
    ];
    await saveNotifications(notifications);

    // Activity logs
    final logs = [
      ActivityLog(id: generateId(), actorId: 'admin1', actorName: 'Raj Sharma', action: 'Created task "Pick Order #1001"', entityType: ActivityEntityType.task, entityId: 'task1', entityName: 'Pick Order #1001', timestamp: now.subtract(const Duration(hours: 1))),
      ActivityLog(id: generateId(), actorId: 'admin1', actorName: 'Raj Sharma', action: 'Created task "Load Truck TR-002"', entityType: ActivityEntityType.task, entityId: 'task2', entityName: 'Load Truck TR-002', timestamp: now.subtract(const Duration(minutes: 50))),
      ActivityLog(id: generateId(), actorId: 'worker1', actorName: 'John Smith', action: 'Updated task status to In Progress', entityType: ActivityEntityType.task, entityId: 'task1', entityName: 'Pick Order #1001', timestamp: now.subtract(const Duration(minutes: 40))),
      ActivityLog(id: generateId(), actorId: 'worker1', actorName: 'John Smith', action: 'Completed task "Inventory Audit - Zone B"', entityType: ActivityEntityType.task, entityId: 'task4', entityName: 'Inventory Audit - Zone B', timestamp: now.subtract(const Duration(hours: 1))),
    ];
    for (final log in logs) {
      await addActivityLog(log);
    }
  }
}