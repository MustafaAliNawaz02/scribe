import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../utils/app_theme.dart';
import 'auth_providers.dart';

class AppSettingsState {
  const AppSettingsState({required this.themeMode, required this.fontScale, required this.palette});
  final ThemeMode themeMode;
  final double fontScale;
  final AppPalette palette;

  AppSettingsState copyWith({ThemeMode? themeMode, double? fontScale, AppPalette? palette}) => AppSettingsState(
        themeMode: themeMode ?? this.themeMode,
        fontScale: fontScale ?? this.fontScale,
        palette: palette ?? this.palette,
      );
}

/// Live app settings; changes persist and rebuild the app immediately.
class SettingsNotifier extends Notifier<AppSettingsState> {
  @override
  AppSettingsState build() {
    final s = ref.watch(settingsServiceProvider);
    return AppSettingsState(themeMode: s.themeMode, fontScale: s.fontScale, palette: s.palette);
  }

  Future<void> setThemeMode(ThemeMode mode) async {
    await ref.read(settingsServiceProvider).setThemeMode(mode);
    state = state.copyWith(themeMode: mode);
  }

  Future<void> setFontScale(double scale) async {
    await ref.read(settingsServiceProvider).setFontScale(scale);
    state = state.copyWith(fontScale: scale);
  }

  Future<void> setPalette(AppPalette palette) async {
    await ref.read(settingsServiceProvider).setPalette(palette);
    state = state.copyWith(palette: palette);
  }
}

final settingsProvider =
    NotifierProvider<SettingsNotifier, AppSettingsState>(SettingsNotifier.new);
