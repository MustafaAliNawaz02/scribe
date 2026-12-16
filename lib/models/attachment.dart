import 'enums.dart';

export 'enums.dart' show UploadState;

class Attachment {
  const Attachment({
    required this.id,
    required this.transcriptId,
    this.localPath,
    required this.storagePath,
    this.downloadUrl,
    this.caption,
    this.width,
    this.height,
    this.sizeBytes,
    required this.uploadState,
    required this.createdAt,
  });

  factory Attachment.fromMap(Map<String, Object?> m) => Attachment(
        id: m['id']! as String,
        transcriptId: m['transcript_id']! as String,
        localPath: m['local_path'] as String?,
        storagePath: m['storage_path']! as String,
        downloadUrl: m['download_url'] as String?,
        caption: m['caption'] as String?,
        width: m['width'] as int?,
        height: m['height'] as int?,
        sizeBytes: m['size_bytes'] as int?,
        uploadState: UploadState.parse(m['upload_state'] as String?),
        createdAt: m['created_at']! as int,
      );

  final String id;
  final String transcriptId;
  final String? localPath;
  final String storagePath;
  final String? downloadUrl;
  final String? caption;
  final int? width;
  final int? height;
  final int? sizeBytes;
  final UploadState uploadState;
  final int createdAt;
}
