import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../services/auth_service.dart';
import '../services/groq_service.dart';
import '../utils/env.dart';
import '../services/settings_service.dart';

/// Overridden in main() with the initialised SharedPreferences instance.
final sharedPrefsProvider = Provider<SharedPreferences>(
    (ref) => throw UnimplementedError('sharedPrefsProvider not overridden'));

final settingsServiceProvider =
    Provider<SettingsService>((ref) => SettingsService(ref.watch(sharedPrefsProvider)));

final authServiceProvider =
    Provider<AuthService>((ref) => AuthService(ref.watch(settingsServiceProvider)));

final authStateProvider = StreamProvider<User?>(
    (ref) => ref.watch(authServiceProvider).authStateChanges);

/// Groq key: secure-storage override if set, else the build-time key.
final groqServiceProvider = Provider<GroqService>((ref) {
  final settings = ref.watch(settingsServiceProvider);
  return GroqService(
      apiKey: () => settings.groqKeyOverride.isNotEmpty ? settings.groqKeyOverride : Env.groqApiKey);
});
