import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:waresphere/utils/constants.dart';

/// Manages theme mode with SharedPreferences persistence.
/// Defaults to light mode for a consistent first-run experience.
class ThemeProvider extends ChangeNotifier {
  /// Start with light mode — overridden by [loadTheme] on startup.
  ThemeMode _themeMode = ThemeMode.light;

  ThemeMode get themeMode => _themeMode;

  /// Returns true when dark mode is explicitly set.
  bool get isDark => _themeMode == ThemeMode.dark;

  Future<void> loadTheme() async {
    final prefs = await SharedPreferences.getInstance();
    final stored = prefs.getString(AppConstants.keyThemeMode);
    if (stored == 'dark') {
      _themeMode = ThemeMode.dark;
    } else {
      // 'light' or null (first run) → always default to light
      _themeMode = ThemeMode.light;
    }
    notifyListeners();
  }

  /// Explicitly set a [ThemeMode] and persist it.
  Future<void> setThemeMode(ThemeMode mode) async {
    _themeMode = mode;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(AppConstants.keyThemeMode, mode == ThemeMode.dark ? 'dark' : 'light');
  }

  /// Toggle between light and dark.
  Future<void> toggleTheme() async {
    await setThemeMode(isDark ? ThemeMode.light : ThemeMode.dark);
  }
}
