/// App-wide constants for WareSphere WMS
library;

class AppConstants {
  AppConstants._();

  // App Info
  static const String appName = 'WareSphere';
  static const String appVersion = '1.0.0';
  static const String appSubtitle = 'Warehouse Management System';

  // SharedPreferences Keys
  static const String keyCurrentUser = 'current_user';
  static const String keyUsers = 'users';
  static const String keyProducts = 'products';
  static const String keyInboundOrders = 'inbound_orders';
  static const String keyOutboundOrders = 'outbound_orders';
  static const String keyZones = 'zones';
  static const String keyWorkers = 'workers';
  static const String keyVehicles = 'vehicles';
  static const String keyTasks = 'tasks';
  static const String keyNotifications = 'notifications';
  static const String keyActivityLogs = 'activity_logs';
  static const String keyThemeMode = 'theme_mode';
  static const String keyChatMessages = 'chat_messages';

  // Demo Credentials
  static const String demoAdminEmail = 'admin@warehouse.com';
  static const String demoWorkerEmail = 'john@warehouse.com';
  static const String demoPassword = 'password123';

  // Pagination
  static const int pageSize = 20;

  // Low-stock threshold multiplier
  static const double lowStockMultiplier = 1.5;
}
