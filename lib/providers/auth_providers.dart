import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../services/auth_service.dart';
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
