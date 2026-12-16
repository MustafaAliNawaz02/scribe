double _asDouble(Object? v, [double fallback = 0]) =>
    v is num ? v.toDouble() : double.tryParse('$v') ?? fallback;

int _asInt(Object? v, [int fallback = 0]) =>
    v is num ? v.toInt() : int.tryParse('$v') ?? fallback;

class GroqSegment {
  const GroqSegment({
    required this.id,
    required this.start,
    required this.end,
    required this.text,
    required this.avgLogprob,
    required this.noSpeechProb,
  });

  factory GroqSegment.fromJson(Map<String, dynamic> json) => GroqSegment(
        id: _asInt(json['id']),
        start: _asDouble(json['start']),
        end: _asDouble(json['end']),
        text: (json['text'] as String?) ?? '',
        avgLogprob: _asDouble(json['avg_logprob']),
        noSpeechProb: _asDouble(json['no_speech_prob']),
      );

  final int id;
  final double start;
  final double end;
  final String text;
  final double avgLogprob;
  final double noSpeechProb;
}

class GroqTranscription {
  const GroqTranscription({
    required this.text,
    required this.language,
    required this.duration,
    required this.segments,
    this.requestId,
  });

  factory GroqTranscription.fromJson(Map<String, dynamic> json) {
    final rawSegments = json['segments'];
    final xGroq = json['x_groq'];
    return GroqTranscription(
      text: (json['text'] as String?) ?? '',
      language: (json['language'] as String?) ?? '',
      duration: _asDouble(json['duration']),
      segments: rawSegments is List
          ? rawSegments
              .whereType<Map<String, dynamic>>()
              .map(GroqSegment.fromJson)
              .toList()
          : const [],
      requestId: xGroq is Map ? xGroq['id'] as String? : null,
    );
  }

  final String text;
  final String language;
  final double duration;
  final List<GroqSegment> segments;
  final String? requestId;
}

class GroqModelInfo {
  const GroqModelInfo({
    required this.id,
    required this.ownedBy,
    required this.active,
    required this.contextWindow,
  });

  factory GroqModelInfo.fromJson(Map<String, dynamic> json) => GroqModelInfo(
        id: (json['id'] as String?) ?? '',
        ownedBy: (json['owned_by'] as String?) ?? '',
        active: json['active'] as bool? ?? true,
        contextWindow: _asInt(json['context_window']),
      );

  final String id;
  final String ownedBy;
  final bool active;
  final int contextWindow;
}
