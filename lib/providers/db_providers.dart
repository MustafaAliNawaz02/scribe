import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../services/connectivity_service.dart';
import '../services/firestore_service.dart';
import '../services/local_db/daos/attachment_dao.dart';
import '../services/local_db/daos/folder_dao.dart';
import '../services/local_db/daos/library_dao.dart';
import '../services/local_db/daos/stats_dao.dart';
import '../services/local_db/daos/outbox_dao.dart';
import '../services/local_db/daos/preset_dao.dart';
import '../services/local_db/daos/transcript_dao.dart';
import '../services/local_db/database.dart';
import '../services/repositories/folder_repository.dart';
import '../services/repositories/preset_repository.dart';
import '../services/repositories/transcript_repository.dart';
import 'auth_providers.dart';

/// Signed-in user's uid, or null.
final currentUidProvider = Provider<String?>(
    (ref) => ref.watch(authStateProvider).value?.uid ?? FirebaseAuth.instance.currentUser?.uid);

/// One database per user; created on login and closed on logout.
final databaseProvider = Provider<AppDatabase>((ref) {
  final uid = ref.watch(currentUidProvider);
  if (uid == null) throw StateError('No signed-in user');
  final db = AppDatabase.forUser(uid);
  ref.onDispose(db.close);
  return db;
});

final transcriptDaoProvider = Provider((ref) => TranscriptDao(ref.watch(databaseProvider)));
final folderDaoProvider = Provider((ref) => FolderDao(ref.watch(databaseProvider)));
final presetDaoProvider = Provider((ref) => PresetDao(ref.watch(databaseProvider)));
final attachmentDaoProvider = Provider((ref) => AttachmentDao(ref.watch(databaseProvider)));
final outboxDaoProvider = Provider((ref) => OutboxDao(ref.watch(databaseProvider)));

final folderRepositoryProvider = Provider((ref) => FolderRepository(
    ref.watch(databaseProvider), ref.watch(folderDaoProvider), ref.watch(outboxDaoProvider)));
final presetRepositoryProvider = Provider((ref) => PresetRepository(
    ref.watch(databaseProvider), ref.watch(presetDaoProvider), ref.watch(outboxDaoProvider)));
final transcriptRepositoryProvider = Provider((ref) => TranscriptRepository(
    ref.watch(databaseProvider),
    ref.watch(transcriptDaoProvider),
    ref.watch(attachmentDaoProvider),
    ref.watch(outboxDaoProvider)));

final connectivityServiceProvider = Provider((ref) => ConnectivityService());

final firestoreServiceProvider = Provider((ref) {
  final uid = ref.watch(currentUidProvider);
  if (uid == null) throw StateError('No signed-in user');
  return FirestoreService(uid);
});

final foldersStreamProvider = StreamProvider((ref) => ref.watch(folderRepositoryProvider).watchAll());
final presetsStreamProvider = StreamProvider((ref) => ref.watch(presetRepositoryProvider).watchAll());
final transcriptsStreamProvider =
    StreamProvider((ref) => ref.watch(transcriptRepositoryProvider).watchAll());

final libraryDaoProvider = Provider((ref) => LibraryDao(ref.watch(databaseProvider)));
final statsDaoProvider = Provider((ref) => StatsDao(ref.watch(databaseProvider)));
