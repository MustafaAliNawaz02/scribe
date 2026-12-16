import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../utils/app_theme.dart';
import '../utils/constants.dart';

/// Typed wrapper around SharedPreferences.
class SettingsService {
  SettingsService(this._prefs, [FlutterSecureStorage? secure])
      : _secure = secure ?? const FlutterSecureStorage();
  final SharedPreferences _prefs;
  final FlutterSecureStorage _secure;

  String _groqKeyOverride = '';

  /// Load secure values into memory so getters can stay synchronous.
  Future<void> load() async {
    _groqKeyOverride = await _secure.read(key: PrefKeys.groqKeyOverride) ?? '';
  }

  /// User-supplied Groq key; empty means "use the built-in key".
  String get groqKeyOverride => _groqKeyOverride;

  Future<void> setGroqKeyOverride(String key) async {
    _groqKeyOverride = key.trim();
    if (_groqKeyOverride.isEmpty) {
      await _secure.delete(key: PrefKeys.groqKeyOverride);
    } else {
      await _secure.write(key: PrefKeys.groqKeyOverride, value: _groqKeyOverride);
    }
  }

  bool get keepOriginalVideo => _prefs.getBool(PrefKeys.keepOriginalVideo) ?? false;

  Future<void> setKeepOriginalVideo(bool v) => _prefs.setBool(PrefKeys.keepOriginalVideo, v);

  /// Default transcription language: auto | en | ur.
  String get defaultLanguage => _prefs.getString(PrefKeys.defaultLanguage) ?? 'auto';

  Future<void> setDefaultLanguage(String v) => _prefs.setString(PrefKeys.defaultLanguage, v);

  String get defaultVocabHint => _prefs.getString(PrefKeys.defaultVocabHint) ?? '';

  Future<void> setDefaultVocabHint(String v) => _prefs.setString(PrefKeys.defaultVocabHint, v);

  bool get showTimestamps => _prefs.getBool(PrefKeys.showTimestamps) ?? true;

  Future<void> setShowTimestamps(bool v) => _prefs.setBool(PrefKeys.showTimestamps, v);

  bool get autoScrollTranscript => _prefs.getBool(PrefKeys.autoScrollTranscript) ?? true;

  Future<void> setAutoScrollTranscript(bool v) => _prefs.setBool(PrefKeys.autoScrollTranscript, v);

  /// Max characters per Send-to-AI part (min 5000).
  int get sendToAiMaxChars => (_prefs.getInt(PrefKeys.sendToAiMaxChars) ?? 100000).clamp(5000, 1 << 30);

  Future<void> setSendToAiMaxChars(int v) => _prefs.setInt(PrefKeys.sendToAiMaxChars, v);

  bool get notificationsEnabled => _prefs.getBool(PrefKeys.notificationsEnabled) ?? true;

  Future<void> setNotificationsEnabled(bool v) =>
      _prefs.setBool(PrefKeys.notificationsEnabled, v);

  ThemeMode get themeMode {
    final name = _prefs.getString(PrefKeys.themeMode);
    return ThemeMode.values.firstWhere((m) => m.name == name,
        orElse: () => ThemeMode.system);
  }

  Future<void> setThemeMode(ThemeMode m) =>
      _prefs.setString(PrefKeys.themeMode, m.name);

  AppPalette get palette => AppPalette.parse(_prefs.getString(PrefKeys.palette));

  Future<void> setPalette(AppPalette p) => _prefs.setString(PrefKeys.palette, p.name);

  double get fontScale =>
      _prefs.getDouble(PrefKeys.fontScale) ?? UiConstants.defaultFontScale;

  Future<void> setFontScale(double v) => _prefs.setDouble(PrefKeys.fontScale, v);

  bool get rememberMe => _prefs.getBool(PrefKeys.rememberMe) ?? true;

  Future<void> setRememberMe(bool v) => _prefs.setBool(PrefKeys.rememberMe, v);

  String get rememberedEmail => _prefs.getString(PrefKeys.rememberedEmail) ?? '';

  Future<void> setRememberedEmail(String v) =>
      v.isEmpty ? _prefs.remove(PrefKeys.rememberedEmail) : _prefs.setString(PrefKeys.rememberedEmail, v);
}
