import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/outbox_item.dart';
import '../models/sync_status.dart';
import '../services/storage_service.dart';
import '../services/sync_service.dart';
import 'db_providers.dart';

/// Kept alive while a user is signed in; stopped on logout (provider disposed).
final syncServiceProvider = Provider<SyncService>((ref) {
  final service = SyncService(
    remote: ref.watch(firestoreServiceProvider),
    connectivity: ref.watch(connectivityServiceProvider),
    outbox: ref.watch(outboxDaoProvider),
    transcripts: ref.watch(transcriptDaoProvider),
    folders: ref.watch(folderDaoProvider),
    presets: ref.watch(presetDaoProvider),
    attachments: ref.watch(attachmentDaoProvider),
    files: SupabaseStorageService(),
  );
  service.start();
  ref.onDispose(service.dispose);
  return service;
});

final syncStatusProvider = StreamProvider<SyncStatus>((ref) async* {
  final service = ref.watch(syncServiceProvider);
  yield service.currentStatus;
  yield* service.status;
});

final pendingSyncItemsProvider =
    StreamProvider<List<OutboxItem>>((ref) => ref.watch(syncServiceProvider).pendingItems);

final onlineProvider =
    StreamProvider<bool>((ref) => ref.watch(connectivityServiceProvider).onlineChanges);
