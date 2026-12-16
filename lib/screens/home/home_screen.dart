import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../models/transcript.dart';
import '../../providers/db_providers.dart';
import '../../providers/job_providers.dart';
import '../../providers/transcript_providers.dart';
import '../../utils/constants.dart';
import '../../utils/formatters.dart';
import '../../widgets/empty_state.dart';
import '../../widgets/sync_badge.dart';
import '../../widgets/transcript_card.dart';

/// Greeting, "new transcription" actions, jobs in progress, recent items and
/// a small weekly summary.
class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(userProfileProvider).value;
    final active = ref.watch(activeJobsProvider).value ?? const <Transcript>[];
    final name = (user?.displayName ?? '').trim();

    return Scaffold(
      appBar: AppBar(
        title: const Text(AppConstants.appName),
        actions: [
          const SyncBadge(),
          IconButton(
            tooltip: 'Profile',
            onPressed: () => context.push(Routes.profile),
            icon: CircleAvatar(
              radius: 14,
              backgroundImage: user?.photoURL == null ? null : NetworkImage(user!.photoURL!),
              child: user?.photoURL == null ? const Icon(Icons.person, size: 16) : null,
            ),
          ),
        ],
      ),
      body: Column(children: [
        const OfflineBanner(),
        Expanded(
          // Live drift stream: recent transcripts update as jobs finish.
          child: Builder(
            builder: (context) {
              final allAsync = ref.watch(transcriptsStreamProvider);
              final all = allAsync.value ?? const <Transcript>[];
              final recent = all.where((t) => !t.status.isActive).take(LayoutConstants.recentCount).toList();
              return Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: LayoutConstants.expandedMinWidth),
                  child: ListView(
                    padding: const EdgeInsets.all(UiConstants.fieldGap),
                    children: [
                      Text(name.isEmpty ? 'Welcome' : 'Hi, $name',
                          style: Theme.of(context).textTheme.headlineSmall),
                      const SizedBox(height: UiConstants.fieldGap),
                      const _NewTranscriptionCard(),
                      if (active.isNotEmpty) ...[
                        const _SectionTitle('In progress'),
                        for (final t in active) TranscriptCard(transcript: t),
                      ],
                      const _WeekSummary(),
                      _SectionTitle('Recent',
                          action: recent.isEmpty
                              ? null
                              : TextButton(onPressed: () => context.go(Routes.library), child: const Text('See all'))),
                      if (allAsync.isLoading && !allAsync.hasValue)
                        const Center(child: CircularProgressIndicator())
                      else if (all.isEmpty)
                        const SizedBox(
                          height: 260,
                          child: EmptyState(
                            icon: Icons.graphic_eq,
                            title: 'Transcribe your first recording',
                            message: 'Long lectures and videos are fine.\n'
                                'Add vocabulary hints for names and jargon.\n'
                                'Use "Send to AI" to get notes in your own AI app.',
                          ),
                        )
                      else
                        for (final t in recent) TranscriptCard(transcript: t),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
      ]),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.text, {this.action});
  final String text;
  final Widget? action;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(top: UiConstants.fieldGap, bottom: LayoutConstants.smallGap),
        child: Row(children: [
          Expanded(child: Text(text, style: Theme.of(context).textTheme.titleMedium)),
          ?action,
        ]),
      );
}

class _NewTranscriptionCard extends StatelessWidget {
  const _NewTranscriptionCard();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      color: theme.colorScheme.primaryContainer,
      child: Padding(
        padding: const EdgeInsets.all(UiConstants.fieldGap),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('New transcription',
              style: theme.textTheme.titleMedium?.copyWith(color: theme.colorScheme.onPrimaryContainer)),
          const SizedBox(height: LayoutConstants.smallGap),
          Text('Audio or video, any length.',
              style: theme.textTheme.bodyMedium?.copyWith(color: theme.colorScheme.onPrimaryContainer)),
          const SizedBox(height: UiConstants.fieldGap),
          Wrap(spacing: LayoutConstants.gap, runSpacing: LayoutConstants.gap, children: [
            FilledButton.icon(
              onPressed: () => context.push(Routes.newTranscription),
              icon: const Icon(Icons.upload_file),
              label: const Text('Choose file'),
            ),
            OutlinedButton.icon(
              onPressed: () => context.go(Routes.record),
              icon: const Icon(Icons.mic),
              label: const Text('Record'),
            ),
          ]),
        ]),
      ),
    );
  }
}

/// Minutes and count for the last 7 days; tap for Insights.
class _WeekSummary extends ConsumerWidget {
  const _WeekSummary();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final days = ref.watch(minutesPerDayProvider(7)).value ?? const [];
    final totals = ref.watch(statsTotalsProvider).value;
    if (totals == null || totals.count == 0) return const SizedBox.shrink();
    final minutes = days.fold<double>(0, (a, d) => a + d.minutes);
    return Padding(
      padding: const EdgeInsets.only(top: UiConstants.fieldGap),
      child: Card(
        child: ListTile(
          leading: const Icon(Icons.insights),
          title: Text('${formatDuration((minutes * 60000).round())} transcribed this week'),
          subtitle: Text('${totals.count} transcript${totals.count == 1 ? '' : 's'} · '
              '${formatDuration(totals.durationMs)} in total'),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => context.push(Routes.stats),
        ),
      ),
    );
  }
}
