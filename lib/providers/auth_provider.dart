import 'package:flutter/foundation.dart';
import 'package:waresphere/models/user.dart';
import 'package:waresphere/services/data_service.dart';

/// Manages authentication state across the app.
class AuthProvider extends ChangeNotifier {
  User? _currentUser;
  bool _isLoading = false;
  String? _error;

  User? get currentUser => _currentUser;
  bool get isLoading => _isLoading;
  String? get error => _error;
  bool get isLoggedIn => _currentUser != null;
  bool get isAdmin => _currentUser?.role == UserRole.admin;

  /// Load persisted session on app start.
  Future<void> loadCurrentUser() async {
    _currentUser = await DataService.instance.getCurrentUser();
    notifyListeners();
  }

  Future<bool> login(String email, String password) async {
    _isLoading = true;
    _error = null;
    notifyListeners();

    final user = await DataService.instance.login(email, password);

    _isLoading = false;
    if (user != null) {
      _currentUser = user;
      notifyListeners();
      return true;
    } else {
      _error = 'Invalid email or password.';
      notifyListeners();
      return false;
    }
  }

  Future<bool> signup({
    required String email,
    required String password,
    required String name,
    required UserRole role,
    String? phone,
    String? department,
  }) async {
    _isLoading = true;
    _error = null;
    notifyListeners();

    final user = await DataService.instance.signup(
      email: email,
      password: password,
      name: name,
      role: role,
      phone: phone,
      department: department,
    );

    _isLoading = false;
    if (user != null) {
      _currentUser = user;
      // Persist session
      await DataService.instance.login(email, password);
      notifyListeners();
      return true;
    } else {
      _error = 'An account with this email already exists.';
      notifyListeners();
      return false;
    }
  }

  Future<void> updateProfile(User updated) async {
    await DataService.instance.updateUser(updated);
    _currentUser = updated;
    notifyListeners();
  }

  Future<void> logout() async {
    await DataService.instance.logout();
    _currentUser = null;
    notifyListeners();
  }

  void clearError() {
    _error = null;
    notifyListeners();
  }
}
