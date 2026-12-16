import 'package:material_ui/material_ui.dart' show Color;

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

class PrefKeys {
  const PrefKeys._();

  static const String themeMode = 'theme_mode';
  static const String palette = 'color_palette';
  static const String fontScale = 'transcript_font_scale';
  static const String rememberMe = 'remember_me';
  static const String rememberedEmail = 'remembered_email';
  static const String groqKeyOverride = 'groq_api_key';
  static const String keepOriginalVideo = 'keep_original_video';
  static const String defaultLanguage = 'default_language';
  static const String notificationsEnabled = 'notifications_enabled';
  static const String defaultVocabHint = 'default_vocab_hint';
  static const String showTimestamps = 'show_timestamps';
  static const String autoScrollTranscript = 'auto_scroll_transcript';
  static const String sendToAiMaxChars = 'send_to_ai_max_chars';
}

class AuthConstants {
  const AuthConstants._();

  /// Web OAuth client id (public) from google-services.json; needed by
  /// google_sign_in v7 on Android to obtain an ID token for Firebase.
  static const String googleServerClientId =
      '718989186126-i6bc0etj6gfbjds6k6i6dst314f9t3c0.apps.googleusercontent.com';
  static const int minPasswordLength = 8;
  static const int maxPasswordLength = 64;
  static const int minNameLength = 2;
  static const int maxNameLength = 50;
  static const int resetCooldownSeconds = 60;
  static const String usersCollection = 'users';
}

class UiConstants {
  const UiConstants._();

  static const double pagePadding = 24;
  static const double fieldGap = 16;
  static const double minFontScale = 0.85;
  static const double maxFontScale = 1.5;
  static const double defaultFontScale = 1.0;
}

class Routes {
  const Routes._();

  static const String splash = '/splash';
  static const String login = '/login';
  static const String register = '/register';
  static const String forgot = '/forgot-password';
  static const String home = '/home';
  static const String spike = '/debug/spike';
  static const String newTranscription = '/new';
  static const String data = '/debug/data';
  static const String record = '/record';
  static const String settings = '/settings';
  static const String transcriptBase = '/transcript';
  static String transcript(String id, {int? atMs}) =>
      atMs == null ? '/transcript/$id' : '/transcript/$id?t=$atMs';
  static String photoViewer(String transcriptId, int index) =>
      '/transcript/$transcriptId/photos/$index';
  static const String library = '/library';
  static const String folders = '/folders';
  static const String presets = '/presets';
  static const String presetNew = '/presets/new';
  static String presetEdit(String id) => '/presets/$id';
  static const String stats = '/stats';
  static const String profile = '/settings/profile';
  static const String about = '/settings/about';
  static const String privacy = '/settings/privacy';

  /// New transcription pre-filled with a file (recorder, share sheet).
  static String newWithFile(String path, String source) =>
      '$newTranscription?path=${Uri.encodeComponent(path)}&source=$source';
}

class LayoutConstants {
  const LayoutConstants._();

  static const double compactMaxWidth = 600;
  static const double expandedMinWidth = 840;
  static const double cardRadius = 12;
  static const double gap = 8;
  static const double smallGap = 4;
  static const double playerBarHeight = 132;
  static const double thumbnailSize = 112;
  static const double chartHeight = 220;
  static const double avatarRadius = 44;
  static const int photoGridColumns = 3;
  static const int photoGridColumnsWide = 5;
  static const int recentCount = 5;
  static const int previewMaxLines = 2;
  static const Duration searchDebounce = Duration(milliseconds: 250);
  static const Duration minSplash = Duration(milliseconds: 800);
}

/// Eight folder colours (index stored in the DB).
class FolderColors {
  const FolderColors._();

  // Solarized accents.
  static const List<Color> all = [
    Color(0xFF268BD2), // blue
    Color(0xFF2AA198), // cyan
    Color(0xFF859900), // green
    Color(0xFFB58900), // yellow
    Color(0xFFCB4B16), // orange
    Color(0xFFDC322F), // red
    Color(0xFFD33682), // magenta
    Color(0xFF6C71C4), // violet
  ];

  static Color of(int index) => all[index.clamp(0, all.length - 1)];
}

class PlayerConstants {
  const PlayerConstants._();

  static const Duration skip = Duration(seconds: 10);
  static const List<double> speeds = [0.75, 1.0, 1.25, 1.5, 2.0];
}

class LanguageOptions {
  const LanguageOptions._();

  static const Map<String, String> labels = {'auto': 'Auto-detect', 'en': 'English', 'ur': 'Urdu'};
  static const String hint =
      'Auto may pick Hindi for mixed Urdu/Hindi speech. Choosing English on non-English audio '
      'gives an English translation instead of a transcript.';
}

class LegalText {
  const LegalText._();

  static const String about =
      'Scribe turns long audio and video recordings into searchable, timestamped transcripts. '
      'Send any transcript to the AI app you already use with one tap.';
  static const String privacy = '''
- Your audio and video files stay on this phone.
- Audio is sent to Groq only to be transcribed (see Groq's own privacy policy).
- Transcripts, folders and prompt presets are stored in Firebase Firestore under your account so they sync across devices.
- Photos you attach are stored in Supabase Storage at public but unguessable links.
- Deleting a transcript also deletes its photos and its cloud copy.
- Settings → Delete account permanently removes your account and all of its data.''';
  static const String credits =
      'Transcription: Groq (Whisper large-v3 turbo). Auth & sync: Firebase. Image storage: Supabase. '
      'Audio processing: FFmpeg.';
}

class DataConstants {
  const DataConstants._();

  static const int folderNameMax = 40;
  static const int presetNameMax = 40;
  static const int presetBodyMin = 10;
  static const int presetBodyMax = 4000;
  static const int vocabularyHintMax = 500;
  static const int folderColorCount = 8;
  static const int segmentsPerChunkDoc = 400;
  static const int firestoreBatchLimit = 500;
  static const int previewChars = 280;
  static const int schemaVersion = 1;
  static const Duration remoteTimeout = Duration(seconds: 20);
  static const int maxBackoffSeconds = 600;
}

/// Default prompt presets (PLAN.md section 9).
class DefaultPresets {
  const DefaultPresets._();

  static const List<({String name, String body})> all = [
    (
      name: 'Summary',
      body: 'Summarise the following transcript. Start with a 3-sentence overview, then list the key points as bullets. Keep names, numbers and technical terms exactly as written.'
    ),
    (
      name: 'Study notes',
      body: 'Turn this transcript into well-structured study notes: headings, bullet points, definitions of key terms, and any formulas or worked examples mentioned. Fix obvious transcription errors.'
    ),
    (
      name: 'Flashcards',
      body: "Create 15–25 question/answer flashcards covering the most important facts and concepts in this transcript. Format each as 'Q: …' then 'A: …'."
    ),
    (
      name: 'Action items',
      body: 'From this meeting transcript, list all decisions made, action items (with owner and deadline if mentioned), and open questions.'
    ),
    (
      name: 'Explain simply',
      body: 'Explain the content of this transcript in simple language for someone new to the topic. Use short paragraphs and concrete examples.'
    ),
    (
      name: 'Clean transcript',
      body: 'Rewrite this transcript as clean, readable paragraphs: remove filler words and false starts and fix punctuation, but do not summarise or drop any content.'
    ),
  ];
}

class JobConstants {
  const JobConstants._();

  static const double prepareProgressShare = 0.15;
  static const int foregroundServiceId = 256;
  static const String foregroundChannelId = 'job_progress';
  static const String foregroundChannelName = 'Transcription progress';
  static const String resultChannelId = 'transcription_status';
  static const String resultChannelName = 'Transcription results';
  static const String payloadTranscriptPrefix = 'transcript:';
  static const Duration rateLimitPoll = Duration(seconds: 1);
}

class MediaExtensions {
  const MediaExtensions._();

  static const List<String> allowed = [
    'mp3', 'm4a', 'aac', 'wav', 'ogg', 'opus', 'flac', 'amr', '3gp',
    'mp4', 'mov', 'mkv', 'webm',
  ];
  static const Set<String> video = {'mp4', 'mov', 'mkv', 'webm', '3gp'};
}

class ExportConstants {
  const ExportConstants._();

  static const int srtLineWidth = 42;
  static const int srtMaxLines = 2;
  static const String fontSansAsset = 'assets/fonts/NotoSans-Regular.ttf';
  static const String fontArabicAsset = 'assets/fonts/NotoNaskhArabic-Regular.ttf';
  static const int minSendMaxChars = 5000;
}

class ImageConstants {
  const ImageConstants._();

  static const String bucket = 'attachments';
  static const int maxEdge = 1600;
  static const int avatarEdge = 512;
  static const int jpegQuality = 80;
  static const int maxPick = 10;
  static const int captionMax = 200;
}
