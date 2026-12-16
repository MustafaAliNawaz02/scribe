import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../models/folder.dart';
import '../../models/transcript.dart';
import '../../providers/db_providers.dart';
import '../../utils/constants.dart';
import '../../utils/formatters.dart';
import '../../widgets/dialogs.dart';
import '../../widgets/transcript_actions.dart';

/// Details about the source file and the transcription, with quick edits.
class InfoTab extends ConsumerWidget {
  const InfoTab({super.key, required this.transcript});
  final Transcript transcript;

  static String sizeLabel(int bytes) {
    if (bytes >= 1 << 30) return '${(bytes / (1 << 30)).toStringAsFixed(1)} GB';
    if (bytes >= 1 << 20) return '${(bytes / (1 << 20)).toStringAsFixed(1)} MB';
    return '${(bytes / 1024).ceil()} KB';
  }

  static const _sourceLabels = {
    SourceType.audioFile: 'Audio file',
    SourceType.videoFile: 'Video file',
    SourceType.recording: 'Recorded in Scribe',
    SourceType.shared: 'Shared from another app',
  };

  Future<void> _deleteOriginal(BuildContext context, WidgetRef ref) async {
    final ok = await confirmDialog(context,
        title: 'Delete original video?',
        message: 'Frees space on your phone. The transcript and its audio stay, but the video '
            'picture will no longer play.',
        confirmLabel: 'Delete video');
    if (!ok) return;
    final freed = await ref.read(transcriptRepositoryProvider).deleteOriginalMedia(transcript.id);
    if (context.mounted) showSnack(context, 'Freed ${sizeLabel(freed)}');
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = transcript;
    final theme = Theme.of(context);
    final folders = ref.watch(foldersStreamProvider).value ?? const <Folder>[];
    final folder = folders.where((f) => f.id == t.folderId).firstOrNull;
    final created = DateFormat('d MMM yyyy, HH:mm').format(DateTime.fromMillisecondsSinceEpoch(t.createdAt));
    final language = LanguageOptions.labels[t.language] ?? t.language;

    Widget row(IconData icon, String label, String value) => ListTile(
          dense: true,
          leading: Icon(icon),
          title: Text(label, style: theme.textTheme.labelMedium),
          subtitle: Text(value, style: theme.textTheme.bodyLarge),
        );

    return ListView(padding: const EdgeInsets.only(bottom: 160), children: [
      row(Icons.insert_drive_file_outlined, 'File', t.originalFileName),
      row(Icons.input, 'Source', _sourceLabels[t.sourceType] ?? t.sourceType.name),
      row(Icons.event, 'Created', created),
      row(Icons.timer_outlined, 'Duration', formatDuration(t.durationMs)),
      row(Icons.sd_storage_outlined, 'Original size', sizeLabel(t.fileSizeBytes)),
      row(Icons.translate, 'Language',
          t.detectedLanguage == null ? language : '$language (detected: ${t.detectedLanguage})'),
      if (t.status == TranscriptStatus.done) row(Icons.short_text, 'Words', '${t.wordCount}'),
      if ((t.vocabularyHint ?? '').isNotEmpty) row(Icons.spellcheck, 'Vocabulary hints', t.vocabularyHint!),
      const Divider(),
      ListTile(
        leading: Icon(Icons.folder_outlined, color: folder == null ? null : FolderColors.of(folder.color)),
        title: const Text('Folder'),
        subtitle: Text(folder?.name ?? 'No folder'),
        trailing: const Icon(Icons.chevron_right),
        onTap: () => moveTranscriptToFolder(context, ref, t),
      ),
      ListTile(
        leading: const Icon(Icons.sell_outlined),
        title: const Text('Tags'),
        subtitle: t.tags.isEmpty
            ? const Text('None')
            : Padding(
                padding: const EdgeInsets.only(top: LayoutConstants.smallGap),
                child: Wrap(spacing: LayoutConstants.smallGap, runSpacing: LayoutConstants.smallGap, children: [
                  for (final tag in t.tags) Chip(label: Text(tag), visualDensity: VisualDensity.compact),
                ]),
              ),
        trailing: const Icon(Icons.edit_outlined),
        onTap: () => editTranscriptTags(context, ref, t),
      ),
      if (t.isVideo && t.originalMediaPath != null)
        ListTile(
          leading: const Icon(Icons.video_file_outlined),
          title: const Text('Delete original video'),
          subtitle: const Text('Keep the transcript and audio, free up space'),
          onTap: () => _deleteOriginal(context, ref),
        ),
    ]);
  }
}
