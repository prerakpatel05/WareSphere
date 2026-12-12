/// App-wide constants for WareSphere WMS
library;

class AppConstants {
  AppConstants._();

  // App Info
  static const String appName = 'WareSphere';
  static const String appVersion = '1.0.0';
  static const String appSubtitle = 'Warehouse Management System';

  // SharedPreferences Keys (local operational data only)
  static const String keyMockSeeded = 'mock_data_seeded';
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

  // Pagination
  static const int pageSize = 20;

  // Low-stock threshold multiplier
  static const double lowStockMultiplier = 1.5;
}
