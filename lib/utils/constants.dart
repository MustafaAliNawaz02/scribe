/// App-wide constants. Keep magic numbers and strings out of widgets.
class AppConstants {
  const AppConstants._();

  static const String appName = 'Scribe';
}

class GroqConstants {
  const GroqConstants._();

  static const String baseUrl = 'https://api.groq.com/openai/v1';
  static const String whisperModel = 'whisper-large-v3-turbo';
  static const Duration requestTimeout = Duration(minutes: 5);
  static const int maxPromptChars = 800;
  static const int contextTailChars = 200;
  static const List<Duration> serverRetryBackoff = [
    Duration(seconds: 2),
    Duration(seconds: 8),
    Duration(seconds: 30),
  ];
  static const int defaultRetryAfterSeconds = 60;
}

class MediaConstants {
  const MediaConstants._();

  static const int chunkSeconds = 600;
  static const int singleChunkMaxSeconds = 660;
  static const int fallbackChunkSeconds = 300;
  static const String opusBitrate = '24k';
  static const int sampleRate = 16000;
}

class FilterConstants {
  const FilterConstants._();

  static const double noSpeechThreshold = 0.8;
  static const double lowLogProbThreshold = -1.0;
  static const int maxIdenticalRun = 3;
}
