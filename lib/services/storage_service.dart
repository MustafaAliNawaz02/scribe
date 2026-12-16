import 'dart:io';

/// Remote image storage (Supabase in production). Kept as an interface so the
/// sync service does not depend on a concrete backend.
abstract class RemoteFileStore {
  /// Uploads [file] to [path] and returns the public URL.
  Future<String> upload(String path, File file);

  Future<void> delete(List<String> paths);
}
