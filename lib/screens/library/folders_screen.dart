import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../models/folder.dart';
import '../../models/library_query.dart';
import '../../models/transcript.dart';
import '../../providers/db_providers.dart';
import '../../providers/library_providers.dart';
import '../../utils/constants.dart';
import '../../utils/error_mapper.dart';
import '../../widgets/dialogs.dart';
import '../../widgets/empty_state.dart';
import '../../widgets/folder_dialog.dart';

/// Create, edit and delete folders. Tapping a folder filters the Library.
class FoldersScreen extends ConsumerWidget {
  const FoldersScreen({super.key});

  Future<void> _delete(BuildContext context, WidgetRef ref, Folder f, int count) async {
    final ok = await confirmDialog(context,
        title: 'Delete "${f.name}"?',
        message: count == 0
            ? 'The folder is empty.'
            : 'Its $count transcript${count == 1 ? '' : 's'} will be kept and moved to "No folder".');
    if (!ok || !context.mounted) return;
    try {
      await ref.read(folderRepositoryProvider).delete(f.id);
      if (context.mounted) showSnack(context, 'Folder deleted');
    } catch (e) {
      if (context.mounted) showSnack(context, friendlyError(e));
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final folders = ref.watch(foldersStreamProvider);
    final transcripts = ref.watch(transcriptsStreamProvider).value ?? const <Transcript>[];
    final counts = <String, int>{};
    for (final t in transcripts) {
      if (t.folderId != null) counts[t.folderId!] = (counts[t.folderId!] ?? 0) + 1;
    }

    return Scaffold(
      appBar: AppBar(title: const Text('Folders')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => showFolderDialog(context, ref),
        icon: const Icon(Icons.create_new_folder_outlined),
        label: const Text('New folder'),
      ),
      body: folders.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => ErrorView(message: friendlyError(e)),
        data: (list) {
          if (list.isEmpty) {
            return EmptyState(
              icon: Icons.folder_outlined,
              title: 'No folders yet',
              message: 'Group transcripts by course or project. A folder can also hold '
                  'vocabulary hints and a default language for new transcripts.',
              actionLabel: 'Create folder',
              onAction: () => showFolderDialog(context, ref),
            );
          }
          return ListView.builder(
            padding: const EdgeInsets.only(bottom: 88),
            itemCount: list.length,
            itemBuilder: (_, i) {
              final f = list[i];
              final count = counts[f.id] ?? 0;
              return ListTile(
                leading: CircleAvatar(
                  backgroundColor: FolderColors.of(f.color),
                  child: const Icon(Icons.folder, color: Colors.white),
                ),
                title: Text(f.name),
                subtitle: Text([
                  '$count transcript${count == 1 ? '' : 's'}',
                  if (f.defaultLanguage != null && f.defaultLanguage != 'auto')
                    LanguageOptions.labels[f.defaultLanguage] ?? f.defaultLanguage!,
                  if ((f.vocabularyHint ?? '').isNotEmpty) 'has hints',
                ].join(' · ')),
                onTap: () {
                  ref.read(libraryQueryProvider.notifier).set(const LibraryQuery().copyWith(folderIds: {f.id}));
                  context.go(Routes.library);
                },
                trailing: PopupMenuButton<String>(
                  tooltip: 'Folder actions',
                  onSelected: (v) {
                    if (v == 'edit') showFolderDialog(context, ref, folder: f);
                    if (v == 'delete') _delete(context, ref, f, count);
                  },
                  itemBuilder: (_) => const [
                    PopupMenuItem(value: 'edit', child: Text('Edit')),
                    PopupMenuItem(value: 'delete', child: Text('Delete')),
                  ],
                ),
              );
            },
          );
        },
      ),
    );
  }
}
