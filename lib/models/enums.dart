enum TranscriptStatus {
  queued,
  preparing,
  transcribing,
  waitingForNetwork,
  rateLimited,
  done,
  failed,
  cancelled;

  static TranscriptStatus parse(String? v) => TranscriptStatus.values
      .firstWhere((s) => s.name == v, orElse: () => TranscriptStatus.failed);

  /// States the worker may still be driving.
  bool get isActive => this == queued || this == preparing || this == transcribing ||
      this == waitingForNetwork || this == rateLimited;
}

enum SourceType {
  audioFile,
  videoFile,
  recording,
  shared;

  static SourceType parse(String? v) =>
      SourceType.values.firstWhere((s) => s.name == v, orElse: () => SourceType.audioFile);
}

enum UploadState {
  pending,
  uploaded,
  failed;

  static UploadState parse(String? v) =>
      UploadState.values.firstWhere((s) => s.name == v, orElse: () => UploadState.pending);
}

enum OutboxOp { upsert, delete }

enum EntityType { transcript, folder, preset, attachment, profile }
