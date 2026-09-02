import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:waresphere/models/user.dart';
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

/// Singleton local-persistence service for HarborFlow WMS.
///
/// All data is stored in SharedPreferences as JSON strings.
/// Firebase can be wired in by replacing the get/save methods with
/// Firestore stream subscriptions while keeping the same public API.
class DataService {
  static DataService? _instance;
  static DataService get instance => _instance ??= DataService._();
  DataService._();

  SharedPreferences? _prefs;

  // â”€â”€â”€ Initialise â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€

  Future<void> initialize() async {
    _prefs = await SharedPreferences.getInstance();
    await _initializeMockData();
  }

  // â”€â”€â”€ Authentication â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€

  /// Authenticate with email + password. Password is stored as-is for demo;
  /// replace with bcrypt / Firebase Auth in production.
  Future<User?> login(String email, String password) async {
    final users = await getUsers();
    try {
      final user = users.firstWhere(
        (u) => u.email.toLowerCase() == email.toLowerCase(),
      );
      // Demo: any stored password matches. In production compare hashed value.
      final storedPw = _prefs!.getString('pw_${user.id}') ?? AppConstants.demoPassword;
      if (password == storedPw) {
        await _prefs!.setString(
            AppConstants.keyCurrentUser, jsonEncode(user.toJson()));
        return user;
      }
    } catch (_) {
      return null;
    }
    return null;
  }

  Future<void> logout() async {
    await _prefs!.remove(AppConstants.keyCurrentUser);
  }

  Future<User?> getCurrentUser() async {
    final json = _prefs!.getString(AppConstants.keyCurrentUser);
    if (json != null) return User.fromJson(jsonDecode(json));
    return null;
  }

  /// Register a new user. Returns the created [User] or null if email exists.
  Future<User?> signup({
    required String email,
    required String password,
    required String name,
    required UserRole role,
    String? phone,
    String? department,
  }) async {
    final users = await getUsers();
    final exists = users.any((u) => u.email.toLowerCase() == email.toLowerCase());
    if (exists) return null;

    final newUser = User(
      id: generateId(),
      email: email,
      name: name,
      role: role,
      createdAt: DateTime.now(),
      phone: phone,
      department: department,
    );
    users.add(newUser);
    await saveUsers(users);

    // Persist password (plaintext for demo â€” use hashing in production)
    await _prefs!.setString('pw_${newUser.id}', password);

    // If employee, also create a Worker record
    if (role == UserRole.worker) {
      final workers = await getWorkers();
      workers.add(Worker(
        id: newUser.id,
        name: name,
        email: email,
        phone: phone ?? '',
        role: WorkerRole.picker,
        hireDate: DateTime.now(),
        createdAt: DateTime.now(),
      ));
      await saveWorkers(workers);
    }

    return newUser;
  }

  /// Update user profile
  Future<void> updateUser(User updated) async {
    final users = await getUsers();
    final idx = users.indexWhere((u) => u.id == updated.id);
    if (idx != -1) users[idx] = updated;
    await saveUsers(users);
    // Refresh session if same user
    final current = await getCurrentUser();
    if (current?.id == updated.id) {
      await _prefs!.setString(
          AppConstants.keyCurrentUser, jsonEncode(updated.toJson()));
    }
  }

  // â”€â”€â”€ Users â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€

  Future<List<User>> getUsers() async {
    final list = _prefs!.getStringList(AppConstants.keyUsers) ?? [];
    return list.map((j) => User.fromJson(jsonDecode(j))).toList();
  }

  Future<void> saveUsers(List<User> users) async {
    await _prefs!.setStringList(
      AppConstants.keyUsers,
      users.map((u) => jsonEncode(u.toJson())).toList(),
    );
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
    if (_prefs!.getStringList(AppConstants.keyUsers) == null) {
      await _createMockData();
    }
  }

  Future<void> _createMockData() async {
    final now = DateTime.now();

    // Users
    final users = [
      User(
        id: 'admin1',
        email: 'admin@warehouse.com',
        name: 'Raj Sharma',
        role: UserRole.admin,
        createdAt: now,
        phone: '+91 98765 43210',
        department: 'Management',
      ),
      User(
        id: 'worker1',
        email: 'john@warehouse.com',
        name: 'John Smith',
        role: UserRole.worker,
        createdAt: now,
        phone: '+91 98765 00101',
        department: 'Picking',
      ),
      User(
        id: 'worker2',
        email: 'sarah@warehouse.com',
        name: 'Sarah Johnson',
        role: UserRole.worker,
        createdAt: now,
        phone: '+91 98765 00102',
        department: 'Logistics',
      ),
      User(
        id: 'worker3',
        email: 'mike@warehouse.com',
        name: 'Mike Davis',
        role: UserRole.worker,
        createdAt: now,
        phone: '+91 98765 00103',
        department: 'Packing',
      ),
    ];
    await saveUsers(users);
    // Set demo password for all
    for (final u in users) {
      await _prefs!.setString('pw_${u.id}', AppConstants.demoPassword);
    }

    // Zones
    final zones = [
      Zone(id: 'zone1', name: 'Receiving Area', code: 'RCV-A', type: ZoneType.receiving, capacity: 100, currentOccupancy: 45, createdAt: now),
      Zone(id: 'zone2', name: 'Storage Zone A', code: 'STG-A', type: ZoneType.storage, capacity: 500, currentOccupancy: 320, createdAt: now),
      Zone(id: 'zone3', name: 'Storage Zone B', code: 'STG-B', type: ZoneType.storage, capacity: 500, currentOccupancy: 180, createdAt: now),
      Zone(id: 'zone4', name: 'Picking Area', code: 'PCK-A', type: ZoneType.picking, capacity: 200, currentOccupancy: 75, createdAt: now),
      Zone(id: 'zone5', name: 'Shipping Dock', code: 'SHP-A', type: ZoneType.shipping, capacity: 150, currentOccupancy: 30, createdAt: now),
    ];
    await saveZones(zones);

    // Products
    final products = [
      Product(id: 'prod1', name: 'Laptop Computer', sku: 'TECH-001', batchNumber: 'B2024001', quantity: 25, minStockLevel: 10, zoneId: 'zone2', category: 'Electronics', unitPrice: 89999, supplierId: 'sup1', createdAt: now),
      Product(id: 'prod2', name: 'Office Chair', sku: 'FURN-002', batchNumber: 'B2024002', quantity: 8, minStockLevel: 15, zoneId: 'zone3', category: 'Furniture', unitPrice: 24999, supplierId: 'sup2', createdAt: now),
      Product(id: 'prod3', name: 'Wireless Mouse', sku: 'TECH-003', batchNumber: 'B2024003', quantity: 150, minStockLevel: 50, zoneId: 'zone2', category: 'Electronics', unitPrice: 2999, supplierId: 'sup1', createdAt: now),
      Product(id: 'prod4', name: 'Printer Paper (500 Sheets)', sku: 'SUPP-004', batchNumber: 'B2024004', quantity: 5, minStockLevel: 20, zoneId: 'zone3', category: 'Supplies', unitPrice: 1299, supplierId: 'sup3', createdAt: now, expiryDate: now.add(const Duration(days: 365))),
      Product(id: 'prod5', name: 'USB-C Hub', sku: 'TECH-005', batchNumber: 'B2024005', quantity: 60, minStockLevel: 20, zoneId: 'zone2', category: 'Electronics', unitPrice: 3499, supplierId: 'sup1', createdAt: now),
      Product(id: 'prod6', name: 'Standing Desk', sku: 'FURN-006', batchNumber: 'B2024006', quantity: 4, minStockLevel: 5, zoneId: 'zone3', category: 'Furniture', unitPrice: 42999, supplierId: 'sup2', createdAt: now),
    ];
    await saveProducts(products);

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
        TaskComment(id: 'cmt1', authorId: 'admin1', authorName: 'Raj Sharma', message: 'Please prioritise â€” customer is waiting.', createdAt: now.subtract(const Duration(minutes: 45))),
        TaskComment(id: 'cmt2', authorId: 'worker1', authorName: 'John Smith', message: 'On it! Already picked 2 units.', createdAt: now.subtract(const Duration(minutes: 30))),
      ]),
      Task(id: 'task2', title: 'Load Truck TR-002', description: 'Load outbound shipment of 20 boxes of Printer Paper. Ensure proper securing.', type: TaskType.load, priority: TaskPriority.medium, status: TaskStatus.pending, assignedWorkerId: 'worker2', assignedWorkerIds: ['worker2'], dueDate: now.add(const Duration(hours: 4)), createdAt: now, createdByUserId: 'admin1', progressPercent: 0),
      Task(id: 'task3', title: 'Pack Order #1005', description: 'Pack 10 units of Wireless Mouse for dispatch. Use bubble wrap for protection.', type: TaskType.pack, priority: TaskPriority.low, status: TaskStatus.pending, assignedWorkerId: 'worker3', assignedWorkerIds: ['worker3'], dueDate: now.add(const Duration(hours: 6)), createdAt: now, createdByUserId: 'admin1', progressPercent: 0),
      Task(id: 'task4', title: 'Inventory Audit â€” Zone B', description: 'Perform physical count of all items in Storage Zone B and update records.', type: TaskType.audit, priority: TaskPriority.medium, status: TaskStatus.completed, assignedWorkerId: 'worker1', assignedWorkerIds: ['worker1', 'worker3'], dueDate: now.subtract(const Duration(hours: 2)), completedDate: now.subtract(const Duration(hours: 1)), createdAt: now.subtract(const Duration(days: 1)), createdByUserId: 'admin1', progressPercent: 100),
      Task(id: 'task5', title: 'Forklift Maintenance Check', description: 'Inspect FL-001 for hydraulic fluid levels, tyre pressure, and safety systems.', type: TaskType.maintenance, priority: TaskPriority.urgent, status: TaskStatus.pending, assignedWorkerId: 'worker2', assignedWorkerIds: ['worker2'], dueDate: now.add(const Duration(minutes: 30)), createdAt: now.subtract(const Duration(hours: 2)), createdByUserId: 'admin1', progressPercent: 0),
    ];
    await saveTasks(tasks);

    // Notifications
    final notifications = [
      AppNotification(id: 'notif1', title: 'New Task Assigned', body: 'You have been assigned: Pick Order #1001', type: NotificationType.taskAssigned, createdAt: now.subtract(const Duration(hours: 1)), targetUserId: 'worker1', relatedEntityId: 'task1', relatedEntityType: 'task'),
      AppNotification(id: 'notif2', title: 'âš ï¸ Low Stock Alert', body: 'Office Chair is below minimum stock level (8 remaining)', type: NotificationType.lowStock, createdAt: now.subtract(const Duration(minutes: 30)), targetUserId: '', relatedEntityId: 'prod2', relatedEntityType: 'inventory'),
      AppNotification(id: 'notif3', title: 'New Task Assigned', body: 'You have been assigned: Load Truck TR-002', type: NotificationType.taskAssigned, createdAt: now, targetUserId: 'worker2', relatedEntityId: 'task2', relatedEntityType: 'task'),
      AppNotification(id: 'notif4', title: 'ðŸ”´ Urgent: Deadline Soon', body: 'Forklift Maintenance Check is due in 30 minutes!', type: NotificationType.taskDeadline, createdAt: now, targetUserId: 'worker2', relatedEntityId: 'task5', relatedEntityType: 'task'),
    ];
    await saveNotifications(notifications);

    // Activity logs
    final logs = [
      ActivityLog(id: generateId(), actorId: 'admin1', actorName: 'Raj Sharma', action: 'Created task "Pick Order #1001"', entityType: ActivityEntityType.task, entityId: 'task1', entityName: 'Pick Order #1001', timestamp: now.subtract(const Duration(hours: 1))),
      ActivityLog(id: generateId(), actorId: 'admin1', actorName: 'Raj Sharma', action: 'Created task "Load Truck TR-002"', entityType: ActivityEntityType.task, entityId: 'task2', entityName: 'Load Truck TR-002', timestamp: now.subtract(const Duration(minutes: 50))),
      ActivityLog(id: generateId(), actorId: 'worker1', actorName: 'John Smith', action: 'Updated task status to In Progress', entityType: ActivityEntityType.task, entityId: 'task1', entityName: 'Pick Order #1001', timestamp: now.subtract(const Duration(minutes: 40))),
      ActivityLog(id: generateId(), actorId: 'worker1', actorName: 'John Smith', action: 'Completed task "Inventory Audit â€” Zone B"', entityType: ActivityEntityType.task, entityId: 'task4', entityName: 'Inventory Audit â€” Zone B', timestamp: now.subtract(const Duration(hours: 1))),
    ];
    for (final log in logs) {
      await addActivityLog(log);
    }
  }
}