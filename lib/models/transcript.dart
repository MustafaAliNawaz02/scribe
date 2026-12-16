import 'dart:convert';

import 'enums.dart';

export 'enums.dart';

class Transcript {
  const Transcript({
    required this.id,
    required this.title,
    this.folderId,
    this.tags = const [],
    required this.sourceType,
    required this.originalFileName,
    this.originalMediaPath,
    this.audioPath,
    this.isVideo = false,
    this.durationMs,
    required this.fileSizeBytes,
    this.language = 'auto',
    this.detectedLanguage,
    this.vocabularyHint,
    required this.status,
    this.progress = 0,
    this.statusMessage,
    this.chunkCount = 0,
    this.chunksDone = 0,
    this.resumeAt,
    this.fullText = '',
    this.wordCount = 0,
    this.isFavorite = false,
    required this.createdAt,
    required this.updatedAt,
  });

  factory Transcript.fromMap(Map<String, Object?> m) => Transcript(
        id: m['id']! as String,
        title: m['title']! as String,
        folderId: m['folder_id'] as String?,
        tags: (jsonDecode(m['tags']! as String) as List).cast<String>(),
        sourceType: SourceType.parse(m['source_type'] as String?),
        originalFileName: m['original_file_name']! as String,
        originalMediaPath: m['original_media_path'] as String?,
        audioPath: m['audio_path'] as String?,
        isVideo: (m['is_video'] as int? ?? 0) == 1,
        durationMs: m['duration_ms'] as int?,
        fileSizeBytes: m['file_size_bytes']! as int,
        language: m['language'] as String? ?? 'auto',
        detectedLanguage: m['detected_language'] as String?,
        vocabularyHint: m['vocabulary_hint'] as String?,
        status: TranscriptStatus.parse(m['status'] as String?),
        progress: (m['progress'] as num? ?? 0).toDouble(),
        statusMessage: m['status_message'] as String?,
        chunkCount: m['chunk_count'] as int? ?? 0,
        chunksDone: m['chunks_done'] as int? ?? 0,
        resumeAt: m['resume_at'] as int?,
        fullText: m['full_text'] as String? ?? '',
        wordCount: m['word_count'] as int? ?? 0,
        isFavorite: (m['is_favorite'] as int? ?? 0) == 1,
        createdAt: m['created_at']! as int,
        updatedAt: m['updated_at']! as int,
      );

  final String id;
  final String title;
  final String? folderId;
  final List<String> tags;
  final SourceType sourceType;
  final String originalFileName;
  final String? originalMediaPath;
  final String? audioPath;
  final bool isVideo;
  final int? durationMs;
  final int fileSizeBytes;
  final String language;
  final String? detectedLanguage;
  final String? vocabularyHint;
  final TranscriptStatus status;
  final double progress;
  final String? statusMessage;
  final int chunkCount;
  final int chunksDone;
  final int? resumeAt;
  final String fullText;
  final int wordCount;
  final bool isFavorite;
  final int createdAt;
  final int updatedAt;
}
