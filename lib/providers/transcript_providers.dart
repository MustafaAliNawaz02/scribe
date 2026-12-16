import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/attachment.dart';
import '../models/segment.dart';
import '../models/transcript.dart';
import '../services/account_service.dart';
import '../services/local_db/daos/stats_dao.dart';
import '../services/repositories/profile_repository.dart';
import '../services/storage_service.dart';
import 'auth_providers.dart';
import 'db_providers.dart';
import 'job_providers.dart';

/// One transcript, live from drift (null once deleted).
final transcriptProvider = StreamProvider.autoDispose.family<Transcript?, String>(
    (ref, id) => ref.watch(transcriptRepositoryProvider).watchById(id));

final segmentsProvider = StreamProvider.autoDispose.family<List<Segment>, String>(
    (ref, id) => ref.watch(transcriptRepositoryProvider).watchSegments(id));

final attachmentsProvider = StreamProvider.autoDispose.family<List<Attachment>, String>(
    (ref, id) => ref.watch(attachmentRepositoryProvider).watch(id));

final statsTotalsProvider =
    StreamProvider<StatsTotals>((ref) => ref.watch(statsDaoProvider).watchTotals());

final minutesPerDayProvider = StreamProvider.autoDispose.family<List<({String day, double minutes})>, int>(
    (ref, days) => ref.watch(statsDaoProvider).watchMinutesPerDay(days));

final minutesPerFolderProvider = StreamProvider<List<({String folder, double minutes})>>(
    (ref) => ref.watch(statsDaoProvider).watchMinutesPerFolder());

final cumulativeWordsProvider = StreamProvider<List<({String day, int words})>>(
    (ref) => ref.watch(statsDaoProvider).watchCumulativeWords());

final profileRepositoryProvider = Provider((ref) => ProfileRepository(
      uid: ref.watch(currentUidProvider)!,
      outbox: ref.watch(outboxDaoProvider),
      images: ref.watch(imageServiceProvider),
      files: SupabaseStorageService(),
    ));

/// Name / email / photo of the signed-in user (Firebase user changes).
final userProfileProvider = StreamProvider((ref) {
  ref.watch(currentUidProvider);
  return ref.watch(authServiceProvider).userChanges;
});

final accountServiceProvider = Provider((ref) => AccountService(
      uid: ref.watch(currentUidProvider)!,
      auth: ref.watch(authServiceProvider),
      firestore: ref.watch(firestoreServiceProvider),
      storage: SupabaseStorageService(),
      db: ref.watch(databaseProvider),
    ));
