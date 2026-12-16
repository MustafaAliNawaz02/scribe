import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../utils/logger.dart';
import 'auth_service.dart';
import 'firestore_service.dart';
import 'local_db/database.dart';
import 'storage_service.dart';

/// Permanently deletes a user's account: cloud photos, Firestore data,
/// local database and media, then the Firebase user itself.
class AccountService {
  AccountService({
    required this.uid,
    required this.auth,
    required this.firestore,
    required this.storage,
    required this.db,
  });

  static const _tag = 'AccountService';
  final String uid;
  final AuthService auth;
  final FirestoreService firestore;
  final SupabaseStorageService storage;
  final AppDatabase db;

  /// Call after [AuthService.reauthenticate] succeeded.
  Future<void> deleteAccount() async {
    // Stop pending sync work from recreating anything mid-delete.
    await db.customStatement('DELETE FROM outbox');
    try {
      await storage.deleteFolder(uid);
    } catch (e, st) {
      Log.e(_tag, 'Photo cleanup failed; continuing', e, st);
    }
    await firestore.deleteAllUserData();
    await auth.deleteCurrentUser(); // signs out: providers dispose and the DB closes

    // Local files last (best effort).
    try {
      final docs = await getApplicationDocumentsDirectory();
      final media = Directory(p.join(docs.path, 'users', uid));
      if (await media.exists()) await media.delete(recursive: true);
      for (final suffix in const ['', '-wal', '-shm', '-journal']) {
        final f = File(p.join(docs.path, 'scribe_$uid.sqlite$suffix'));
        if (await f.exists()) await f.delete();
      }
    } catch (e, st) {
      Log.e(_tag, 'Local cleanup failed', e, st);
    }
  }
}
