import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../models/prompt_preset.dart';
import '../../providers/db_providers.dart';
import '../../utils/constants.dart';
import '../../utils/error_mapper.dart';
import '../../widgets/dialogs.dart';
import '../../widgets/empty_state.dart';

/// Prompt presets used by "Send to AI". Drag to reorder, swipe to delete.
class PresetsScreen extends ConsumerWidget {
  const PresetsScreen({super.key});

  Future<void> _restore(BuildContext context, WidgetRef ref) async {
    try {
      await ref.read(presetRepositoryProvider).restoreDefaults();
      if (context.mounted) showSnack(context, 'Default presets restored');
    } catch (e) {
      if (context.mounted) showSnack(context, friendlyError(e));
    }
  }

  Future<bool> _confirmDelete(BuildContext context, PromptPreset p) => confirmDialog(context,
      title: 'Delete "${p.name}"?', message: 'You can restore the default presets later from the menu.');

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final presets = ref.watch(presetsStreamProvider);
    return Scaffold(
      appBar: AppBar(
        title: const Text('Prompt presets'),
        actions: [
          PopupMenuButton<String>(
            onSelected: (_) => _restore(context, ref),
            itemBuilder: (_) => const [PopupMenuItem(value: 'restore', child: Text('Restore defaults'))],
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => context.push(Routes.presetNew),
        icon: const Icon(Icons.add),
        label: const Text('New preset'),
      ),
      body: presets.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => ErrorView(message: friendlyError(e)),
        data: (list) {
          if (list.isEmpty) {
            return EmptyState(
              icon: Icons.auto_awesome_outlined,
              title: 'No presets',
              message: 'Presets are instructions that go in front of a transcript when you send it to an AI app.',
              actionLabel: 'Restore defaults',
              onAction: () => _restore(context, ref),
            );
          }
          return ReorderableListView.builder(
            padding: const EdgeInsets.only(bottom: 88),
            itemCount: list.length,
            // newIndex is already adjusted for the removed item.
            onReorderItem: (from, to) {
              final ordered = [...list];
              final item = ordered.removeAt(from);
              ordered.insert(to, item);
              ref.read(presetRepositoryProvider).reorder(ordered);
            },
            itemBuilder: (_, i) {
              final p = list[i];
              return Dismissible(
                key: ValueKey(p.id),
                direction: DismissDirection.endToStart,
                background: Container(
                  color: Theme.of(context).colorScheme.errorContainer,
                  alignment: Alignment.centerRight,
                  padding: const EdgeInsets.only(right: UiConstants.pagePadding),
                  child: Icon(Icons.delete_outline, color: Theme.of(context).colorScheme.onErrorContainer),
                ),
                confirmDismiss: (_) => _confirmDelete(context, p),
                onDismissed: (_) => ref.read(presetRepositoryProvider).delete(p.id),
                child: ListTile(
                  title: Text(p.name),
                  subtitle: Text(p.body, maxLines: 2, overflow: TextOverflow.ellipsis),
                  onTap: () => context.push(Routes.presetEdit(p.id)),
                  trailing: ReorderableDragStartListener(index: i, child: const Icon(Icons.drag_handle)),
                ),
              );
            },
          );
        },
      ),
    );
  }
}
