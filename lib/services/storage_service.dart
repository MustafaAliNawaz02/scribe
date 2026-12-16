import 'dart:io';

import 'package:supabase_flutter/supabase_flutter.dart';

import '../utils/constants.dart';
import '../utils/logger.dart';

/// Remote image storage. An interface so the sync service does not depend on
/// a concrete backend.
abstract class RemoteFileStore {
  /// Uploads [file] to [path] and returns the public URL.
  Future<String> upload(String path, File file);

  Future<void> delete(List<String> paths);
}

/// Supabase Storage implementation. Firebase ID tokens authorise requests
/// (see Supabase third-party auth + docs/supabase_policies.sql).
class SupabaseStorageService implements RemoteFileStore {
  static const _tag = 'SupabaseStorage';

  StorageFileApi get _bucket => Supabase.instance.client.storage.from(ImageConstants.bucket);

  @override
  Future<String> upload(String path, File file) async {
    final bytes = await file.readAsBytes();
    await _bucket.uploadBinary(
      path,
      bytes,
      fileOptions: const FileOptions(contentType: 'image/jpeg', upsert: true),
    );
    return _bucket.getPublicUrl(path);
  }

  @override
  Future<void> delete(List<String> paths) async {
    if (paths.isEmpty) return;
    try {
      await _bucket.remove(paths);
    } catch (e, st) {
      Log.e(_tag, 'Could not delete $paths', e, st);
      rethrow; // let the outbox retry
    }
  }
}
