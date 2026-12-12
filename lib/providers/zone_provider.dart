import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:waresphere/models/user.dart';
import 'package:waresphere/models/zone.dart';
import 'package:waresphere/utils/helpers.dart';

/// Manages the Zone list via real-time Firestore listeners and enforces
/// non-empty zone deletion protection.
class ZoneProvider extends ChangeNotifier {
  final FirebaseFirestore? _firestoreOverride;
  FirebaseFirestore get _firestore => _firestoreOverride ?? FirebaseFirestore.instance;

  ZoneProvider({FirebaseFirestore? firestore})
      : _firestoreOverride = firestore;

  List<Zone> _zones = [];
  bool _isLoading = false;
  String? _error;

  String? _boundUserId;
  StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? _zonesSub;
  bool _isDisposed = false;

  List<Zone> get zones => _zones;
  bool get isLoading => _isLoading;
  String? get error => _error;
  int get activeCount => _zones.where((z) => z.isActive).length;

  Zone? findById(String id) {
    try { return _zones.firstWhere((z) => z.id == id); } catch (_) { return null; }
  }

  // ── Live Listener Binding ────────────────────────────────────────────────

  void bindAuth(User? user) {
    if (_isDisposed) return;

    if (user == null) {
      if (_boundUserId == null && _zones.isEmpty) return;
      _zonesSub?.cancel();
      _zonesSub = null;
      _boundUserId = null;
      _zones = [];
      _isLoading = false;
      _error = null;
      Future.microtask(() {
        if (!_isDisposed) notifyListeners();
      });
      return;
    }

    if (_boundUserId == user.id && _zonesSub != null) return;

    _zonesSub?.cancel();
    _boundUserId = user.id;
    _isLoading = true;
    _error = null;
    Future.microtask(() {
      if (!_isDisposed) notifyListeners();
    });

    _zonesSub = _firestore.collection('zones').snapshots().listen(
      (snap) {
        if (_isDisposed) return;
        _zones = snap.docs
            .map((doc) => Zone.fromFirestore(doc.id, doc.data()))
            .toList()
          ..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
        _isLoading = false;
        _error = null;
        notifyListeners();
      },
      onError: (_) {
        if (_isDisposed) return;
        _isLoading = false;
        _error = 'Failed to stream zones.';
        notifyListeners();
      },
    );
  }

  /// Kept for caller compatibility — Firestore snapshots update in real time.
  void startPolling({int intervalSeconds = 5}) {}

  /// Kept for caller compatibility.
  void stopPolling() {}

  @override
  void dispose() {
    _isDisposed = true;
    _zonesSub?.cancel();
    super.dispose();
  }

  // ── CRUD ─────────────────────────────────────────────────────────────────

  Future<void> loadZones() async {
    if (_isDisposed || _boundUserId == null) return;
    _isLoading = true;
    notifyListeners();
    try {
      final snap = await _firestore.collection('zones').get();
      if (_isDisposed) return;
      _zones = snap.docs
          .map((doc) => Zone.fromFirestore(doc.id, doc.data()))
          .toList()
        ..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
      _error = null;
    } catch (_) {
      _error = 'Failed to load zones.';
    }
    if (_isDisposed) return;
    _isLoading = false;
    notifyListeners();
  }

  Future<void> addZone(Zone zone) async {
    await _firestore
        .collection('zones')
        .doc(zone.id)
        .set(zone.toFirestoreCreate());
  }

  Future<void> updateZone(Zone updated) async {
    await _firestore
        .collection('zones')
        .doc(updated.id)
        .update(updated.toFirestoreUpdate());
  }

  /// Prevents deleting a zone that still contains products in Firestore.
  Future<void> deleteZone(String zoneId) async {
    final productsInZone = await _firestore
        .collection('products')
        .where('zoneId', isEqualTo: zoneId)
        .limit(1)
        .get();
    if (productsInZone.docs.isNotEmpty) {
      throw StateError('Cannot delete a zone that still contains products.');
    }
    await _firestore.collection('zones').doc(zoneId).delete();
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
