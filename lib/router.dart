import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:go_router/go_router.dart';

import 'screens/auth/forgot_password_screen.dart';
import 'screens/auth/login_screen.dart';
import 'screens/auth/register_screen.dart';
import 'screens/debug/spike_screen.dart';
import 'screens/debug/data_debug_screen.dart';
import 'screens/home/home_screen.dart';
import 'screens/jobs/record_screen.dart';
import 'screens/settings/settings_screen.dart';
import 'screens/jobs/new_transcription_screen.dart';
import 'screens/jobs/transcript_detail_screen.dart';
import 'screens/splash/splash_screen.dart';
import 'utils/constants.dart';

/// Tells go_router to re-run redirects when Firebase auth state changes.
class _AuthRefresh extends ChangeNotifier {
  _AuthRefresh(Stream<User?> stream) {
    _sub = stream.listen((_) {
      ready = true;
      notifyListeners();
    });
  }
  late final StreamSubscription<User?> _sub;
  bool ready = false;

  @override
  void dispose() {
    _sub.cancel();
    super.dispose();
  }
}

const _authRoutes = {Routes.login, Routes.register, Routes.forgot};

GoRouter buildRouter() {
  final auth = FirebaseAuth.instance;
  final refresh = _AuthRefresh(auth.authStateChanges());
  return GoRouter(
    initialLocation: Routes.splash,
    refreshListenable: refresh,
    redirect: (context, state) {
      final path = state.matchedLocation;
      if (!refresh.ready) return path == Routes.splash ? null : Routes.splash;
      final signedIn = auth.currentUser != null;
      if (!signedIn) {
        return _authRoutes.contains(path) ? null : Routes.login;
      }
      if (_authRoutes.contains(path) || path == Routes.splash) return Routes.home;
      return null;
    },
    routes: [
      GoRoute(path: Routes.splash, builder: (_, _) => const SplashScreen()),
      GoRoute(path: Routes.login, builder: (_, _) => const LoginScreen()),
      GoRoute(path: Routes.register, builder: (_, _) => const RegisterScreen()),
      GoRoute(path: Routes.forgot, builder: (_, _) => const ForgotPasswordScreen()),
      GoRoute(path: Routes.home, builder: (_, _) => const HomeScreen()),
      GoRoute(path: Routes.newTranscription, builder: (_, _) => const NewTranscriptionScreen()),
      GoRoute(path: Routes.record, builder: (_, _) => const RecordScreen()),
      GoRoute(path: Routes.settings, builder: (_, _) => const SettingsScreen()),
      GoRoute(path: Routes.data, builder: (_, _) => const DataDebugScreen()),
      GoRoute(
        path: '${Routes.transcriptBase}/:id',
        builder: (_, state) => TranscriptDetailScreen(id: state.pathParameters['id']!),
      ),
      GoRoute(path: Routes.spike, builder: (_, _) => const SpikeScreen()),
    ],
  );
}
