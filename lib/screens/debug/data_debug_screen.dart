import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../models/sync_status.dart';
import '../../providers/db_providers.dart';
import '../../providers/sync_providers.dart';
import '../../utils/constants.dart';
import '../../utils/error_mapper.dart';

/// Bare screen to exercise folders, presets and sync (Phase 3 checks).
class DataDebugScreen extends ConsumerWidget {
  const DataDebugScreen({super.key});

  Future<String?> _ask(BuildContext context, String label) async {
    final controller = TextEditingController();
    final value = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(label),
        content: TextField(controller: controller, autofocus: true),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          TextButton(onPressed: () => Navigator.pop(ctx, controller.text), child: const Text('OK')),
        ],
      ),
    );
    controller.dispose();
    return value;
  }

  Future<void> _guard(BuildContext context, Future<void> Function() action) async {
    try {
      await action();
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(friendlyError(e))));
      }
    }
  }

  String _statusText(SyncStatus? s) => switch (s) {
        null => '…',
        SyncedStatus() => 'Synced',
        SyncingStatus() => 'Syncing…',
        PendingStatus(:final count) => '$count pending',
        OfflineStatus() => 'Offline',
        ErrorStatus(:final count) => '$count with errors',
      };

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final folders = ref.watch(foldersStreamProvider).value ?? const [];
    final presets = ref.watch(presetsStreamProvider).value ?? const [];
    final status = ref.watch(syncStatusProvider).value;
    final pending = ref.watch(pendingSyncItemsProvider).value ?? const [];
    final folderRepo = ref.watch(folderRepositoryProvider);
    final presetRepo = ref.watch(presetRepositoryProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Data & sync (debug)')),
      body: ListView(padding: const EdgeInsets.all(UiConstants.fieldGap), children: [
        Row(children: [
          Expanded(child: Text('Sync: ${_statusText(status)}')),
          FilledButton(
              onPressed: () => ref.read(syncServiceProvider).syncNow(),
              child: const Text('Sync now')),
        ]),
        for (final i in pending)
          Text('• ${i.entityType.name}/${i.op.name} ${i.entityId.substring(0, 6)}'
              '${i.lastError == null ? '' : ' ERR: ${i.lastError}'}'),
        const Divider(),
        Row(children: [
          const Expanded(child: Text('Folders')),
          TextButton(
            onPressed: () async {
              final name = await _ask(context, 'Folder name');
              if (name == null || !context.mounted) return;
              await _guard(context, () => folderRepo.create(name: name, color: 0));
            },
            child: const Text('Add'),
          ),
        ]),
        for (final f in folders)
          ListTile(
            dense: true,
            title: Text(f.name),
            trailing: IconButton(
              tooltip: 'Delete folder',
              icon: const Icon(Icons.delete),
              onPressed: () => _guard(context, () => folderRepo.delete(f.id)),
            ),
            onTap: () async {
              final name = await _ask(context, 'Rename folder');
              if (name == null || !context.mounted) return;
              await _guard(context, () => folderRepo.update(f, name: name));
            },
          ),
        const Divider(),
        Row(children: [
          const Expanded(child: Text('Prompt presets')),
          TextButton(
            onPressed: () => _guard(context, presetRepo.restoreDefaults),
            child: const Text('Restore defaults'),
          ),
          TextButton(
            onPressed: () async {
              final name = await _ask(context, 'Preset name');
              if (name == null || !context.mounted) return;
              await _guard(context, () => presetRepo.create(name, 'Summarise this transcript in five bullets.'));
            },
            child: const Text('Add'),
          ),
        ]),
        for (final pr in presets)
          ListTile(
            dense: true,
            title: Text(pr.name),
            subtitle: Text(pr.body, maxLines: 1, overflow: TextOverflow.ellipsis),
            trailing: IconButton(
              tooltip: 'Delete preset',
              icon: const Icon(Icons.delete),
              onPressed: () => _guard(context, () => presetRepo.delete(pr.id)),
            ),
          ),
      ]),
    );
  }
}
