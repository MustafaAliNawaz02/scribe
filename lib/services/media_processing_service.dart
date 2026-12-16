import 'dart:async';
import 'dart:io';

import 'package:ffmpeg_kit_flutter_new_audio/ffmpeg_kit.dart';
import 'package:ffmpeg_kit_flutter_new_audio/ffprobe_kit.dart';
import 'package:ffmpeg_kit_flutter_new_audio/return_code.dart';
import 'package:path/path.dart' as p;

import '../models/app_exception.dart';
import '../utils/constants.dart';
import '../utils/logger.dart';

class MediaInfo {
  const MediaInfo({
    required this.durationMs,
    required this.hasAudio,
    required this.hasVideo,
  });
  final int durationMs;
  final bool hasAudio;
  final bool hasVideo;
}

/// One audio chunk and where it starts in the original recording.
class AudioChunk {
  const AudioChunk({required this.file, required this.offsetMs});
  final File file;
  final int offsetMs;
}

/// ffmpeg / ffprobe wrapper: probe, compress to mono Opus, split in chunks.
class MediaProcessingService {
  static const _tag = 'MediaProcessing';
  int? _activeSessionId;

  Future<MediaInfo> probe(String path) async {
    final session = await FFprobeKit.getMediaInformation(path);
    final info = session.getMediaInformation();
    if (info == null) {
      throw const MediaProcessingException('Could not read this file');
    }
    final seconds = double.tryParse(info.getDuration() ?? '') ?? 0;
    final streams = info.getStreams();
    final hasAudio = streams.any((s) => s.getType() == 'audio');
    final hasVideo = streams.any((s) => s.getType() == 'video');
    if (!hasAudio) throw const NoAudioTrackException();
    return MediaInfo(
      durationMs: (seconds * 1000).round(),
      hasAudio: hasAudio,
      hasVideo: hasVideo,
    );
  }

  /// Extracts the first audio stream as 16 kHz mono Opus (~11 MB per hour).
  Future<void> compress(
    String input,
    String outputOgg, {
    required int durationMs,
    void Function(double progress)? onProgress,
  }) async {
    final args = [
      '-y', '-i', input, '-vn', '-map', '0:a:0',
      '-ac', '1', '-ar', '${MediaConstants.sampleRate}',
      '-c:a', 'libopus', '-b:a', MediaConstants.opusBitrate,
      '-application', 'voip', outputOgg,
    ];
    await _run(args, durationMs: durationMs, onProgress: onProgress);
  }

  /// Splits [audio] into ~[chunkSeconds] pieces. Real start offsets are
  /// accumulated from each chunk's probed duration, because `-c copy` cuts on
  /// packet boundaries rather than exactly on the requested time.
  Future<List<AudioChunk>> split(
    File audio,
    Directory chunkDir, {
    required int durationMs,
    int chunkSeconds = MediaConstants.chunkSeconds,
    bool force = false,
  }) async {
    if (chunkDir.existsSync()) chunkDir.deleteSync(recursive: true);
    chunkDir.createSync(recursive: true);

    if (!force && durationMs <= MediaConstants.singleChunkMaxSeconds * 1000) {
      return [AudioChunk(file: audio, offsetMs: 0)];
    }
    final pattern = p.join(chunkDir.path, 'chunk_%03d.ogg');
    await _run([
      '-y', '-i', audio.path, '-f', 'segment', '-segment_time',
      '$chunkSeconds', '-reset_timestamps', '1', '-c', 'copy', pattern,
    ]);
    final files = chunkDir
        .listSync()
        .whereType<File>()
        .where((f) => p.basename(f.path).startsWith('chunk_'))
        .toList()
      ..sort((a, b) => a.path.compareTo(b.path));

    final chunks = <AudioChunk>[];
    var offsetMs = 0;
    for (final file in files) {
      chunks.add(AudioChunk(file: file, offsetMs: offsetMs));
      final info = await probe(file.path);
      offsetMs += info.durationMs;
    }
    return chunks;
  }

  Future<void> cancel() async {
    final id = _activeSessionId;
    if (id != null) await FFmpegKit.cancel(id);
  }

  Future<void> _run(
    List<String> args, {
    int? durationMs,
    void Function(double progress)? onProgress,
  }) async {
    final done = Completer<void>();
    final session = await FFmpegKit.executeWithArgumentsAsync(
      args,
      (s) async {
        final code = await s.getReturnCode();
        if (ReturnCode.isSuccess(code)) {
          done.complete();
        } else if (ReturnCode.isCancel(code)) {
          done.completeError(const CancelledException());
        } else {
          final logs = await s.getAllLogsAsString();
          Log.e(_tag, 'ffmpeg failed: $logs');
          done.completeError(
              const MediaProcessingException('Could not process this file'));
        }
      },
      null,
      (stats) {
        if (durationMs != null && durationMs > 0 && onProgress != null) {
          onProgress((stats.getTime() / durationMs).clamp(0.0, 1.0));
        }
      },
    );
    _activeSessionId = session.getSessionId();
    try {
      await done.future;
    } finally {
      _activeSessionId = null;
    }
  }
}
