import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'auth_providers.dart';

class AppSettingsState {
  const AppSettingsState({required this.themeMode, required this.fontScale});
  final ThemeMode themeMode;
  final double fontScale;
}

/// Live app settings; changes persist and rebuild the app immediately.
class SettingsNotifier extends Notifier<AppSettingsState> {
  @override
  AppSettingsState build() {
    final s = ref.watch(settingsServiceProvider);
    return AppSettingsState(themeMode: s.themeMode, fontScale: s.fontScale);
  }

  Future<void> setThemeMode(ThemeMode mode) async {
    await ref.read(settingsServiceProvider).setThemeMode(mode);
    state = AppSettingsState(themeMode: mode, fontScale: state.fontScale);
  }

  Future<void> setFontScale(double scale) async {
    await ref.read(settingsServiceProvider).setFontScale(scale);
    state = AppSettingsState(themeMode: state.themeMode, fontScale: scale);
  }
}

final settingsProvider =
    NotifierProvider<SettingsNotifier, AppSettingsState>(SettingsNotifier.new);
