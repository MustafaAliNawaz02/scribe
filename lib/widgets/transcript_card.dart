import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../models/folder.dart';
import '../models/transcript.dart';
import '../providers/db_providers.dart';
import '../utils/constants.dart';
import '../utils/formatters.dart';
import 'transcript_actions.dart';

/// Library/Home card: title, folder, date, duration, status, preview, star.
class TranscriptCard extends ConsumerWidget {
  const TranscriptCard({super.key, required this.transcript, this.child});

  final Transcript transcript;

  /// Extra content below the preview (search hits).
  final Widget? child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = transcript;
    final theme = Theme.of(context);
    final folders = ref.watch(foldersStreamProvider).value ?? const <Folder>[];
    final folder = folders.where((f) => f.id == t.folderId).firstOrNull;
    final date = DateFormat('d MMM yyyy').format(DateTime.fromMillisecondsSinceEpoch(t.createdAt));

    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => context.push(Routes.transcript(t.id)),
        onLongPress: () => showTranscriptActions(context, ref, t),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(UiConstants.fieldGap, LayoutConstants.gap, LayoutConstants.smallGap,
              UiConstants.fieldGap),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Expanded(
                child: Text(t.title,
                    style: theme.textTheme.titleMedium, maxLines: 1, overflow: TextOverflow.ellipsis),
              ),
              IconButton(
                tooltip: t.isFavorite ? 'Remove from favourites' : 'Add to favourites',
                icon: Icon(t.isFavorite ? Icons.star : Icons.star_border),
                color: t.isFavorite ? Theme.of(context).colorScheme.tertiary : null,
                onPressed: () =>
                    ref.read(transcriptRepositoryProvider).setFavorite(t.id, !t.isFavorite),
              ),
              IconButton(
                tooltip: 'More',
                icon: const Icon(Icons.more_vert),
                onPressed: () => showTranscriptActions(context, ref, t),
              ),
            ]),
            Wrap(
              spacing: LayoutConstants.gap,
              runSpacing: LayoutConstants.smallGap,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                if (folder != null) FolderChip(folder: folder),
                Text(date, style: theme.textTheme.bodySmall),
                Text(formatDuration(t.durationMs), style: theme.textTheme.bodySmall),
                StatusBadge(transcript: t),
              ],
            ),
            if (t.status.isActive) ...[
              const SizedBox(height: LayoutConstants.gap),
              Padding(
                padding: const EdgeInsets.only(right: UiConstants.fieldGap),
                child: LinearProgressIndicator(value: t.status == TranscriptStatus.queued ? null : t.progress),
              ),
            ],
            if (t.fullText.isNotEmpty) ...[
              const SizedBox(height: LayoutConstants.gap),
              Padding(
                padding: const EdgeInsets.only(right: UiConstants.fieldGap),
                child: Text(t.fullText,
                    maxLines: LayoutConstants.previewMaxLines,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodyMedium),
              ),
            ],
            ?child,
          ]),
        ),
      ),
    );
  }
}

class FolderChip extends StatelessWidget {
  const FolderChip({super.key, required this.folder});
  final Folder folder;

  @override
  Widget build(BuildContext context) {
    final color = FolderColors.of(folder.color);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: LayoutConstants.gap, vertical: 2),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.15),
        borderRadius: BorderRadius.circular(LayoutConstants.cardRadius),
      ),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        Icon(Icons.folder, size: 14, color: color),
        const SizedBox(width: LayoutConstants.smallGap),
        Text(folder.name, style: Theme.of(context).textTheme.labelSmall),
      ]),
    );
  }
}

/// Small coloured label for the transcript status.
class StatusBadge extends StatelessWidget {
  const StatusBadge({super.key, required this.transcript});
  final Transcript transcript;

  static String label(Transcript t) => switch (t.status) {
        TranscriptStatus.queued => 'Queued',
        TranscriptStatus.preparing => 'Preparing',
        TranscriptStatus.transcribing => 'Transcribing ${(t.progress * 100).round()}%',
        TranscriptStatus.waitingForNetwork => 'Waiting for internet',
        TranscriptStatus.rateLimited => 'Paused (quota)',
        TranscriptStatus.done => '${t.wordCount} words',
        TranscriptStatus.failed => 'Failed',
        TranscriptStatus.cancelled => 'Cancelled',
      };

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final t = transcript;
    final (Color bg, Color fg) = switch (t.status) {
      TranscriptStatus.done => (scheme.surfaceContainerHighest, scheme.onSurfaceVariant),
      TranscriptStatus.failed || TranscriptStatus.cancelled => (scheme.errorContainer, scheme.onErrorContainer),
      _ => (scheme.primaryContainer, scheme.onPrimaryContainer),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: LayoutConstants.gap, vertical: 2),
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(LayoutConstants.cardRadius)),
      child: Text(label(t), style: Theme.of(context).textTheme.labelSmall?.copyWith(color: fg)),
    );
  }
}
