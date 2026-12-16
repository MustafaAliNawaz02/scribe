import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../models/enums.dart';
import '../models/sync_status.dart';
import '../providers/sync_providers.dart';
import '../utils/constants.dart';

/// Cloud icon in AppBars: synced / syncing / pending count / offline / error.
/// Tap opens a sheet with the queue and a "Sync now" button.
class SyncBadge extends ConsumerWidget {
  const SyncBadge({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final status = ref.watch(syncStatusProvider).value ?? const SyncedStatus();
    final (IconData icon, String label, int count) = switch (status) {
      SyncedStatus() => (Icons.cloud_done_outlined, 'All changes synced', 0),
      SyncingStatus() => (Icons.cloud_sync_outlined, 'Syncing…', 0),
      PendingStatus(:final count) => (Icons.cloud_upload_outlined, '$count waiting to sync', count),
      OfflineStatus() => (Icons.cloud_off_outlined, 'Offline: changes will sync later', 0),
      ErrorStatus(:final count) => (Icons.sync_problem, '$count could not sync', count),
    };
    return IconButton(
      tooltip: label,
      onPressed: () => showModalBottomSheet<void>(
        context: context,
        showDragHandle: true,
        builder: (_) => _SyncSheet(label: label),
      ),
      icon: Badge(
        isLabelVisible: count > 0,
        label: Text('$count'),
        child: Icon(icon),
      ),
    );
  }
}

class _SyncSheet extends ConsumerWidget {
  const _SyncSheet({required this.label});
  final String label;

  static String _describe(EntityType t, OutboxOp op) {
    final verb = op == OutboxOp.delete ? 'Delete' : 'Save';
    return '$verb ${t.name}';
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final items = ref.watch(pendingSyncItemsProvider).value ?? const [];
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(
            UiConstants.pagePadding, 0, UiConstants.pagePadding, UiConstants.pagePadding),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text(label, style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: LayoutConstants.gap),
          if (items.isEmpty)
            const Text('Nothing waiting. Your transcripts, folders and presets are backed up.')
          else
            ConstrainedBox(
              constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * 0.4),
              child: ListView(shrinkWrap: true, children: [
                for (final i in items)
                  ListTile(
                    dense: true,
                    leading: Icon(i.lastError == null ? Icons.schedule : Icons.error_outline),
                    title: Text(_describe(i.entityType, i.op)),
                    subtitle: i.lastError == null ? null : Text(i.lastError!, maxLines: 2, overflow: TextOverflow.ellipsis),
                  ),
              ]),
            ),
          const SizedBox(height: LayoutConstants.gap),
          FilledButton.icon(
            onPressed: () {
              ref.read(syncServiceProvider).syncNow();
              Navigator.pop(context);
            },
            icon: const Icon(Icons.sync),
            label: const Text('Sync now'),
          ),
        ]),
      ),
    );
  }
}

/// Thin banner under the AppBar while offline.
class OfflineBanner extends ConsumerWidget {
  const OfflineBanner({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final online = ref.watch(onlineProvider).value ?? true;
    if (online) return const SizedBox.shrink();
    final scheme = Theme.of(context).colorScheme;
    return Material(
      color: scheme.secondaryContainer,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: UiConstants.fieldGap, vertical: LayoutConstants.gap),
        child: Row(children: [
          Icon(Icons.wifi_off, size: 18, color: scheme.onSecondaryContainer),
          const SizedBox(width: LayoutConstants.gap),
          Expanded(
            child: Text("You're offline. Changes will sync later.",
                style: TextStyle(color: scheme.onSecondaryContainer)),
          ),
        ]),
      ),
    );
  }
}
