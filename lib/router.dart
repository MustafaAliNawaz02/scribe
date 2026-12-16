import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'screens/auth/forgot_password_screen.dart';
import 'screens/auth/login_screen.dart';
import 'screens/auth/register_screen.dart';
import 'screens/debug/data_debug_screen.dart';
import 'screens/debug/spike_screen.dart';
import 'screens/home/home_screen.dart';
import 'screens/jobs/new_transcription_screen.dart';
import 'screens/jobs/record_screen.dart';
import 'screens/library/folders_screen.dart';
import 'screens/library/library_screen.dart';
import 'screens/photos/photo_viewer_screen.dart';
import 'screens/presets/preset_edit_screen.dart';
import 'screens/presets/presets_screen.dart';
import 'screens/settings/about_screen.dart';
import 'screens/settings/edit_profile_screen.dart';
import 'screens/settings/privacy_screen.dart';
import 'screens/settings/settings_screen.dart';
import 'screens/shell/home_shell.dart';
import 'screens/splash/splash_screen.dart';
import 'screens/stats/stats_screen.dart';
import 'screens/transcript/transcript_detail_screen.dart';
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

final rootNavigatorKey = GlobalKey<NavigatorState>();

GoRouter buildRouter() {
  final auth = FirebaseAuth.instance;
  final refresh = _AuthRefresh(auth.authStateChanges());

  // Full-screen routes pushed above the bottom navigation.
  GoRoute top(String path, Widget Function(GoRouterState s) build) => GoRoute(
        path: path,
        parentNavigatorKey: rootNavigatorKey,
        builder: (_, state) => build(state),
      );

  return GoRouter(
    navigatorKey: rootNavigatorKey,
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
      top(Routes.splash, (_) => const SplashScreen()),
      top(Routes.login, (_) => const LoginScreen()),
      top(Routes.register, (_) => const RegisterScreen()),
      top(Routes.forgot, (_) => const ForgotPasswordScreen()),
      StatefulShellRoute.indexedStack(
        builder: (_, _, shell) => HomeShell(shell: shell),
        branches: [
          StatefulShellBranch(routes: [GoRoute(path: Routes.home, builder: (_, _) => const HomeScreen())]),
          StatefulShellBranch(
              routes: [GoRoute(path: Routes.library, builder: (_, _) => const LibraryScreen())]),
          StatefulShellBranch(routes: [GoRoute(path: Routes.record, builder: (_, _) => const RecordScreen())]),
          StatefulShellBranch(
              routes: [GoRoute(path: Routes.settings, builder: (_, _) => const SettingsScreen())]),
        ],
      ),
      top(Routes.newTranscription, (s) => NewTranscriptionScreen(
            initialPath: s.uri.queryParameters['path'],
            source: s.uri.queryParameters['source'],
          )),
      top('${Routes.transcriptBase}/:id', (s) => TranscriptDetailScreen(
            id: s.pathParameters['id']!,
            startAtMs: int.tryParse(s.uri.queryParameters['t'] ?? ''),
          )),
      top('${Routes.transcriptBase}/:id/photos/:index', (s) => PhotoViewerScreen(
            transcriptId: s.pathParameters['id']!,
            initialIndex: int.tryParse(s.pathParameters['index']!) ?? 0,
          )),
      top(Routes.folders, (_) => const FoldersScreen()),
      top(Routes.presets, (_) => const PresetsScreen()),
      top(Routes.presetNew, (_) => const PresetEditScreen()),
      top('${Routes.presets}/:id', (s) => PresetEditScreen(presetId: s.pathParameters['id'])),
      top(Routes.stats, (_) => const StatsScreen()),
      top(Routes.profile, (_) => const EditProfileScreen()),
      top(Routes.about, (_) => const AboutScreen()),
      top(Routes.privacy, (_) => const PrivacyScreen()),
      top(Routes.data, (_) => const DataDebugScreen()),
      top(Routes.spike, (_) => const SpikeScreen()),
    ],
  );
}
