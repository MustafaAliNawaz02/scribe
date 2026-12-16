import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../models/folder.dart';
import '../models/transcript.dart';
import '../providers/db_providers.dart';
import '../providers/job_providers.dart';
import '../utils/constants.dart';
import '../utils/error_mapper.dart';
import '../utils/validators.dart';
import 'dialogs.dart';
import 'folder_dialog.dart';

/// Long-press / "more" menu shared by Library, Home and the detail screen.
Future<void> showTranscriptActions(BuildContext context, WidgetRef ref, Transcript t,
    {VoidCallback? onDeleted}) {
  final failed = t.status == TranscriptStatus.failed || t.status == TranscriptStatus.cancelled;
  return showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    builder: (sheet) => SafeArea(
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        ListTile(
          leading: const Icon(Icons.edit_outlined),
          title: const Text('Rename'),
          onTap: () {
            Navigator.pop(sheet);
            renameTranscript(context, ref, t);
          },
        ),
        ListTile(
          leading: const Icon(Icons.drive_file_move_outline),
          title: const Text('Move to folder'),
          onTap: () {
            Navigator.pop(sheet);
            moveTranscriptToFolder(context, ref, t);
          },
        ),
        ListTile(
          leading: const Icon(Icons.sell_outlined),
          title: const Text('Edit tags'),
          onTap: () {
            Navigator.pop(sheet);
            editTranscriptTags(context, ref, t);
          },
        ),
        ListTile(
          leading: Icon(t.isFavorite ? Icons.star : Icons.star_border),
          title: Text(t.isFavorite ? 'Remove from favourites' : 'Add to favourites'),
          onTap: () {
            Navigator.pop(sheet);
            ref.read(transcriptRepositoryProvider).setFavorite(t.id, !t.isFavorite);
          },
        ),
        if (t.status.isActive)
          ListTile(
            leading: const Icon(Icons.stop_circle_outlined),
            title: const Text('Cancel transcription'),
            onTap: () {
              Navigator.pop(sheet);
              ref.read(jobServiceProvider).cancel(t.id);
            },
          ),
        if (failed)
          ListTile(
            leading: const Icon(Icons.refresh),
            title: const Text('Retry'),
            onTap: () {
              Navigator.pop(sheet);
              ref.read(jobServiceProvider).retry(t.id);
            },
          ),
        ListTile(
          leading: Icon(Icons.delete_outline, color: Theme.of(context).colorScheme.error),
          title: const Text('Delete'),
          onTap: () async {
            Navigator.pop(sheet);
            if (await deleteTranscriptWithConfirm(context, ref, t)) onDeleted?.call();
          },
        ),
      ]),
    ),
  );
}

Future<void> _guard(BuildContext context, Future<void> Function() action, {String? success}) async {
  try {
    await action();
    if (success != null && context.mounted) showSnack(context, success);
  } catch (e) {
    if (context.mounted) showSnack(context, friendlyError(e));
  }
}

Future<void> renameTranscript(BuildContext context, WidgetRef ref, Transcript t) async {
  final title = await textInputDialog(context,
      title: 'Rename', initial: t.title, label: 'Title', maxLength: 120, validator: Validators.title);
  if (title == null || title == t.title || !context.mounted) return;
  await _guard(context, () => ref.read(transcriptRepositoryProvider).rename(t.id, title), success: 'Renamed');
}

Future<void> moveTranscriptToFolder(BuildContext context, WidgetRef ref, Transcript t) async {
  final folders = ref.read(foldersStreamProvider).value ?? const <Folder>[];
  final choice = await showModalBottomSheet<({String? id})>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    builder: (sheet) => SafeArea(
      child: ListView(shrinkWrap: true, children: [
        ListTile(
          leading: const Icon(Icons.folder_off_outlined),
          title: const Text('No folder'),
          trailing: t.folderId == null ? const Icon(Icons.check) : null,
          onTap: () => Navigator.pop(sheet, (id: null)),
        ),
        for (final f in folders)
          ListTile(
            leading: Icon(Icons.folder, color: FolderColors.of(f.color)),
            title: Text(f.name),
            trailing: t.folderId == f.id ? const Icon(Icons.check) : null,
            onTap: () => Navigator.pop(sheet, (id: f.id)),
          ),
        ListTile(
          leading: const Icon(Icons.create_new_folder_outlined),
          title: const Text('New folder…'),
          onTap: () async {
            final created = await showFolderDialog(sheet, ref);
            if (created != null && sheet.mounted) Navigator.pop(sheet, (id: created.id));
          },
        ),
      ]),
    ),
  );
  if (choice == null || choice.id == t.folderId || !context.mounted) return;
  await _guard(context, () => ref.read(transcriptRepositoryProvider).moveToFolder(t.id, choice.id),
      success: 'Moved');
}

Future<void> editTranscriptTags(BuildContext context, WidgetRef ref, Transcript t) async {
  final text = await textInputDialog(
    context,
    title: 'Tags',
    initial: t.tags.join(', '),
    label: 'Tags, separated by commas',
    helper: 'Up to 10 tags, letters, numbers, spaces, - and _',
    validator: (v) => Validators.tags(parseTags(v ?? '')),
  );
  if (text == null || !context.mounted) return;
  await _guard(context, () => ref.read(transcriptRepositoryProvider).setTags(t.id, parseTags(text)),
      success: 'Tags saved');
}

/// "a, b ,c" -> [a, b, c] (blank entries dropped).
List<String> parseTags(String text) =>
    text.split(',').map((s) => s.trim()).where((s) => s.isNotEmpty).toList();

/// Returns true when the transcript was deleted.
Future<bool> deleteTranscriptWithConfirm(BuildContext context, WidgetRef ref, Transcript t) async {
  final ok = await confirmDialog(context,
      title: 'Delete "${t.title}"?',
      message: "This deletes the transcript, its audio, photos and cloud copy. This can't be undone.");
  if (!ok || !context.mounted) return false;
  try {
    await ref.read(jobServiceProvider).deleteTranscript(t.id);
    if (context.mounted) showSnack(context, 'Deleted');
    return true;
  } catch (e) {
    if (context.mounted) showSnack(context, friendlyError(e));
    return false;
  }
}
