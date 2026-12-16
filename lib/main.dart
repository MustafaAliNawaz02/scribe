import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'app.dart';
import 'firebase_options.dart';
import 'providers/auth_providers.dart';
import 'providers/job_providers.dart';
import 'services/foreground_service_controller.dart';
import 'services/notification_service.dart';
import 'services/auth_service.dart';
import 'services/settings_service.dart';
import 'utils/env.dart';
import 'utils/logger.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  FlutterError.onError = (details) =>
      Log.e('Flutter', details.exceptionAsString(), details.exception, details.stack);
  PlatformDispatcher.instance.onError = (error, stack) {
    Log.e('Platform', 'Unhandled error', error, stack);
    return true;
  };

  ForegroundServiceController.initCommunicationPort();
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
  // Firebase is the identity provider: Supabase requests carry the Firebase ID token.
  await Supabase.initialize(
    url: Env.supabaseUrl,
    publishableKey: Env.supabaseAnonKey,
    accessToken: () async => FirebaseAuth.instance.currentUser?.getIdToken(),
  );
  final prefs = await SharedPreferences.getInstance();

  // Firebase persists sessions; honour "remember me" explicitly (plan 7.5).
  final settings = SettingsService(prefs);
  await settings.load();
  final auth = AuthService(settings);
  if (auth.currentUser != null && !settings.rememberMe) await auth.signOut();

  final notifications = NotificationService();
  await notifications.init();

  runApp(ProviderScope(
    overrides: [
      sharedPrefsProvider.overrideWithValue(prefs),
      settingsServiceProvider.overrideWithValue(settings),
      notificationServiceProvider.overrideWithValue(notifications),
    ],
    child: const ScribeApp(),
  ));
}
