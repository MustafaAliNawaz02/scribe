import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'app.dart';
import 'firebase_options.dart';
import 'providers/auth_providers.dart';
import 'services/auth_service.dart';
import 'services/settings_service.dart';
import 'utils/logger.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  FlutterError.onError = (details) =>
      Log.e('Flutter', details.exceptionAsString(), details.exception, details.stack);
  PlatformDispatcher.instance.onError = (error, stack) {
    Log.e('Platform', 'Unhandled error', error, stack);
    return true;
  };

  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
  final prefs = await SharedPreferences.getInstance();

  // Firebase persists sessions; honour "remember me" explicitly (plan 7.5).
  final settings = SettingsService(prefs);
  final auth = AuthService(settings);
  if (auth.currentUser != null && !settings.rememberMe) await auth.signOut();

  runApp(ProviderScope(
    overrides: [sharedPrefsProvider.overrideWithValue(prefs)],
    child: const ScribeApp(),
  ));
}
