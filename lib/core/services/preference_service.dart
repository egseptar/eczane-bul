import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Uygulama içi kalıcı tercihleri yöneten servis.
class PreferenceService {
  PreferenceService._();
  static final PreferenceService _instance = PreferenceService._();
  static PreferenceService get instance => _instance;

  final theme = ValueNotifier(ThemeMode.system);

  Future<void> restoreTheme() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      theme.value = switch (prefs.getString('theme_mode')) {
        'light' => ThemeMode.light,
        'dark' => ThemeMode.dark,
        _ => ThemeMode.system,
      };
    } catch (_) {
      theme.value = ThemeMode.system;
    }
  }

  Future<void> selectTheme(ThemeMode mode) async {
    theme.value = mode;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('theme_mode', mode.name);
  }

  static const String _keyIsFirstLaunch = 'is_first_launch_v1';

  /// Kullanıcının onboarding ekranını daha önce tamamlayıp tamamlamadığını kontrol eder.
  Future<bool> isFirstLaunch() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return prefs.getBool(_keyIsFirstLaunch) ?? true;
    } catch (_) {
      return true;
    }
  }

  /// Onboarding tamamlandığında ilk açılış bayrağını false yapar.
  Future<void> setOnboardingCompleted() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_keyIsFirstLaunch, false);
    } catch (_) {}
  }
}
