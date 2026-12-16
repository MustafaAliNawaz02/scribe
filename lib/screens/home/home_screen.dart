import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../providers/auth_providers.dart';
import '../../providers/settings_provider.dart';
import '../../utils/constants.dart';

/// Bare-minimum home for testing; the real Home is built in the UI pass.
class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(authStateProvider).value;
    final settings = ref.watch(settingsProvider);
    final notifier = ref.read(settingsProvider.notifier);
    return Scaffold(
      appBar: AppBar(title: const Text(AppConstants.appName)),
      body: ListView(padding: const EdgeInsets.all(UiConstants.pagePadding), children: [
        Text('Hello, ${user?.displayName ?? user?.email ?? ''}'),
        const SizedBox(height: UiConstants.fieldGap),
        DropdownButton<ThemeMode>(
          value: settings.themeMode,
          items: [
            for (final m in ThemeMode.values) DropdownMenuItem(value: m, child: Text(m.name)),
          ],
          onChanged: (m) => notifier.setThemeMode(m ?? ThemeMode.system),
        ),
        Slider(
          value: settings.fontScale,
          min: UiConstants.minFontScale,
          max: UiConstants.maxFontScale,
          onChanged: notifier.setFontScale,
        ),
        FilledButton(
            onPressed: () => context.push(Routes.spike), child: const Text('Transcription spike')),
        OutlinedButton(
            onPressed: () => ref.read(authServiceProvider).signOut(),
            child: const Text('Sign out')),
      ]),
    );
  }
}
