class Segment {
  const Segment({
    this.id,
    required this.transcriptId,
    required this.idx,
    required this.chunkIndex,
    required this.startMs,
    required this.endMs,
    required this.text,
    this.edited = false,
  });

  factory Segment.fromMap(Map<String, Object?> m) => Segment(
        id: m['id'] as int?,
        transcriptId: m['transcript_id']! as String,
        idx: m['idx']! as int,
        chunkIndex: m['chunk_index']! as int,
        startMs: m['start_ms']! as int,
        endMs: m['end_ms']! as int,
        text: m['text']! as String,
        edited: (m['edited'] as int? ?? 0) == 1,
      );

  final int? id;
  final String transcriptId;
  final int idx;
  final int chunkIndex;
  final int startMs;
  final int endMs;
  final String text;
  final bool edited;
}
