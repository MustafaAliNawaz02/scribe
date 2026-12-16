import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../models/enums.dart';
import '../../providers/auth_providers.dart';
import '../../providers/db_providers.dart';
import '../../providers/job_providers.dart';
import '../../providers/library_providers.dart';
import '../../providers/settings_provider.dart';
import '../../providers/sync_providers.dart';
import '../../utils/constants.dart';
import '../../utils/formatters.dart';

/// Bare-minimum home for testing; the real Home is built in the UI pass.
class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Starting the services is a side effect of watching them while signed in.
    final jobs = ref.watch(jobServiceProvider);
    ref.watch(syncServiceProvider);

    final user = ref.watch(authStateProvider).value;
    final settings = ref.watch(settingsProvider);
    final notifier = ref.read(settingsProvider.notifier);
    final query = ref.watch(libraryQueryProvider);
    final transcripts = ref.watch(libraryListProvider).value ?? const [];
    final results = query.hasText ? (ref.watch(librarySearchProvider).value ?? const []) : const [];

    return Scaffold(
      appBar: AppBar(title: const Text(AppConstants.appName)),
      body: ListView(padding: const EdgeInsets.all(UiConstants.pagePadding), children: [
        Text('Hello, ${user?.displayName ?? user?.email ?? ''}'),
        const SizedBox(height: UiConstants.fieldGap),
        Wrap(spacing: 8, children: [
          FilledButton(
              onPressed: () => context.push(Routes.newTranscription),
              child: const Text('New transcription')),
          FilledButton(onPressed: () => context.push(Routes.record), child: const Text('Record')),
          OutlinedButton(onPressed: () => context.push(Routes.settings), child: const Text('Settings')),
          OutlinedButton(onPressed: () => context.push(Routes.data), child: const Text('Data & sync')),
          OutlinedButton(onPressed: () => context.push(Routes.spike), child: const Text('Spike')),
          OutlinedButton(
              onPressed: () => ref.read(authServiceProvider).signOut(),
              child: const Text('Sign out')),
        ]),
        Row(children: [
          DropdownButton<ThemeMode>(
            value: settings.themeMode,
            items: [for (final m in ThemeMode.values) DropdownMenuItem(value: m, child: Text(m.name))],
            onChanged: (m) => notifier.setThemeMode(m ?? ThemeMode.system),
          ),
          Expanded(
            child: Slider(
              value: settings.fontScale,
              min: UiConstants.minFontScale,
              max: UiConstants.maxFontScale,
              onChanged: notifier.setFontScale,
            ),
          ),
        ]),
        const Divider(),
        TextField(
          decoration: const InputDecoration(labelText: 'Search transcripts'),
          onChanged: ref.read(libraryQueryProvider.notifier).setText,
        ),
        if (query.hasText)
          for (final r in results)
            ListTile(
              title: Text(r.transcript.title),
              subtitle: Text(r.hits.map((h) => '[${formatTimestamp(h.startMs)}] ${h.highlighted}').join('\n')),
              onTap: () => context.push(Routes.transcript(r.transcript.id)),
            ),
        if (query.hasText) const SizedBox.shrink() else const Divider(),
        if (!query.hasText && transcripts.isEmpty) const Text('No transcripts yet'),
        if (!query.hasText)
        for (final t in transcripts)
          ListTile(
            title: Text(t.title),
            subtitle: t.status == TranscriptStatus.done
                ? Text('${formatDuration(t.durationMs)} · ${t.wordCount} words')
                : Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text('${t.status.name}${t.statusMessage == null ? '' : ' · ${t.statusMessage}'}'),
                    if (t.status.isActive) LinearProgressIndicator(value: t.progress),
                  ]),
            onTap: () => context.push(Routes.transcript(t.id)),
            trailing: PopupMenuButton<String>(
              onSelected: (v) {
                if (v == 'cancel') jobs.cancel(t.id);
                if (v == 'retry') jobs.retry(t.id);
                if (v == 'delete') jobs.deleteTranscript(t.id);
              },
              itemBuilder: (_) => [
                if (t.status.isActive) const PopupMenuItem(value: 'cancel', child: Text('Cancel')),
                if (t.status == TranscriptStatus.failed || t.status == TranscriptStatus.cancelled)
                  const PopupMenuItem(value: 'retry', child: Text('Retry')),
                const PopupMenuItem(value: 'delete', child: Text('Delete')),
              ],
            ),
          ),
      ]),
    );
  }
}
