import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:waresphere/models/zone.dart';
import 'package:waresphere/services/data_service.dart';
import 'package:waresphere/utils/helpers.dart';

/// Manages the Zone list with full CRUD and 5-second polling.
class ZoneProvider extends ChangeNotifier {
  List<Zone> _zones = [];
  bool _isLoading = false;
  String? _error;
  Timer? _pollTimer;
  // Guards notifyListeners() from firing after dispose (e.g. mid-poll async gap)
  bool _isDisposed = false;

  List<Zone> get zones => _zones;
  bool get isLoading => _isLoading;
  String? get error => _error;
  int get activeCount => _zones.where((z) => z.isActive).length;

  Zone? findById(String id) {
    try { return _zones.firstWhere((z) => z.id == id); } catch (_) { return null; }
  }

  // ── Polling ──────────────────────────────────────────────────────────────

  void startPolling({int intervalSeconds = 5}) {
    _pollTimer?.cancel();
    _pollTimer = Timer.periodic(Duration(seconds: intervalSeconds), (_) => _silentRefresh());
  }

  void stopPolling() { _pollTimer?.cancel(); _pollTimer = null; }

  Future<void> _silentRefresh() async {
    if (_isDisposed) return;
    try {
      final fresh = await DataService.instance.getZones();
      if (_isDisposed) return; // check again after the await gap
      if (fresh.length != _zones.length) {
        _zones = fresh;
        notifyListeners();
      }
    } catch (_) {}
  }

  @override
  void dispose() {
    _isDisposed = true;
    _pollTimer?.cancel();
    super.dispose();
  }

  // ── CRUD ─────────────────────────────────────────────────────────────────

  Future<void> loadZones() async {
    if (_isDisposed) return;
    _isLoading = true;
    notifyListeners();
    try {
      _zones = await DataService.instance.getZones();
      _error = null;
    } catch (e) {
      _error = 'Failed to load zones.';
    }
    if (_isDisposed) return;
    _isLoading = false;
    notifyListeners();
  }

  Future<void> addZone(Zone zone) async {
    final zones = await DataService.instance.getZones();
    zones.add(zone);
    await DataService.instance.saveZones(zones);
    await loadZones();
  }

  Future<void> updateZone(Zone updated) async {
    final zones = await DataService.instance.getZones();
    final idx = zones.indexWhere((z) => z.id == updated.id);
    if (idx != -1) {
      zones[idx] = updated.copyWith(updatedAt: DateTime.now());
      await DataService.instance.saveZones(zones);
    }
    await loadZones();
  }

  Future<void> deleteZone(String zoneId) async {
    final zones = await DataService.instance.getZones();
    zones.removeWhere((z) => z.id == zoneId);
    await DataService.instance.saveZones(zones);
    await loadZones();
  }

  /// Creates a new Zone with generated ID and current timestamp.
  Zone createZone({
    required String name,
    required String code,
    required ZoneType type,
    required int capacity,
    String description = '',
  }) {
    final now = DateTime.now();
    return Zone(
      id: generateId(),
      name: name,
      code: code,
      type: type,
      capacity: capacity,
      description: description,
      createdAt: now,
      updatedAt: now,
    );
  }
}
