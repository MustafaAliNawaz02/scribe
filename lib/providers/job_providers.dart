import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path_provider/path_provider.dart';

import '../services/foreground_service_controller.dart';
import '../services/image_service.dart';
import '../services/repositories/attachment_repository.dart';
import '../services/media_processing_service.dart';
import '../services/notification_service.dart';
import '../services/transcription_job_service.dart';
import 'auth_providers.dart';
import 'db_providers.dart';

/// Overridden in main() with the initialised instance.
final notificationServiceProvider = Provider<NotificationService>((ref) => NotificationService());

final mediaProcessingProvider = Provider((ref) => MediaProcessingService());

final foregroundServiceProvider = Provider((ref) => ForegroundServiceController());

/// Started after login, stopped on logout (provider disposed with the uid).
final jobServiceProvider = Provider<TranscriptionJobService>((ref) {
  final service = TranscriptionJobService(
    uid: ref.watch(currentUidProvider)!,
    db: ref.watch(databaseProvider),
    dao: ref.watch(transcriptDaoProvider),
    repo: ref.watch(transcriptRepositoryProvider),
    media: ref.watch(mediaProcessingProvider),
    groq: ref.watch(groqServiceProvider),
    connectivity: ref.watch(connectivityServiceProvider),
    notifications: ref.watch(notificationServiceProvider),
    foreground: ref.watch(foregroundServiceProvider),
    settings: ref.watch(settingsServiceProvider),
    docsDir: getApplicationDocumentsDirectory,
    cacheDir: getTemporaryDirectory,
  );
  service.start();
  ref.onDispose(service.stop);
  return service;
});

final activeJobsProvider =
    StreamProvider((ref) => ref.watch(transcriptRepositoryProvider).watchActive());

final imageServiceProvider = Provider((ref) => ImageService());

final attachmentRepositoryProvider = Provider((ref) => AttachmentRepository(
      uid: ref.watch(currentUidProvider)!,
      db: ref.watch(databaseProvider),
      dao: ref.watch(attachmentDaoProvider),
      outbox: ref.watch(outboxDaoProvider),
      images: ref.watch(imageServiceProvider),
      docsDir: getApplicationDocumentsDirectory,
    ));
