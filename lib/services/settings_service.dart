import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../utils/constants.dart';

/// Typed wrapper around SharedPreferences.
class SettingsService {
  SettingsService(this._prefs);
  final SharedPreferences _prefs;

  ThemeMode get themeMode {
    final name = _prefs.getString(PrefKeys.themeMode);
    return ThemeMode.values.firstWhere((m) => m.name == name,
        orElse: () => ThemeMode.system);
  }

  Future<void> setThemeMode(ThemeMode m) =>
      _prefs.setString(PrefKeys.themeMode, m.name);

  double get fontScale =>
      _prefs.getDouble(PrefKeys.fontScale) ?? UiConstants.defaultFontScale;

  Future<void> setFontScale(double v) => _prefs.setDouble(PrefKeys.fontScale, v);

  bool get rememberMe => _prefs.getBool(PrefKeys.rememberMe) ?? true;

  Future<void> setRememberMe(bool v) => _prefs.setBool(PrefKeys.rememberMe, v);

  String get rememberedEmail => _prefs.getString(PrefKeys.rememberedEmail) ?? '';

  Future<void> setRememberedEmail(String v) =>
      v.isEmpty ? _prefs.remove(PrefKeys.rememberedEmail) : _prefs.setString(PrefKeys.rememberedEmail, v);
}
