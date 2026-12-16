import 'dart:async';
import 'dart:io';

import 'package:just_audio/just_audio.dart';
import 'package:material_ui/material_ui.dart';
import 'package:video_player/video_player.dart';

import '../../utils/constants.dart';
import '../../utils/formatters.dart';
import '../../utils/logger.dart';

/// One interface over just_audio (compressed audio) and video_player (the
/// original video, when it was kept) so the transcript can follow either.
class PlaybackController extends ChangeNotifier {
  PlaybackController._();

  static const _tag = 'Playback';

  AudioPlayer? _audio;
  VideoPlayerController? _video;
  final _subs = <StreamSubscription<dynamic>>[];

  Duration position = Duration.zero;
  Duration duration = Duration.zero;
  bool playing = false;
  double speed = 1.0;
  String? error;
  bool get isVideo => _video != null;
  VideoPlayerController? get video => _video;

  /// Prefers the kept original video; falls back to the compressed audio.
  /// Returns null when neither file exists (e.g. synced from another phone).
  static Future<PlaybackController?> open({String? videoPath, String? audioPath}) async {
    final c = PlaybackController._();
    try {
      if (videoPath != null && File(videoPath).existsSync()) {
        await c._openVideo(videoPath);
        return c;
      }
      if (audioPath != null && File(audioPath).existsSync()) {
        await c._openAudio(audioPath);
        return c;
      }
    } catch (e, st) {
      Log.e(_tag, 'Could not open media', e, st);
      c.error = 'This recording could not be played.';
      return c;
    }
    return null;
  }

  Future<void> _openAudio(String path) async {
    final player = AudioPlayer();
    _audio = player;
    duration = await player.setFilePath(path) ?? Duration.zero;
    _subs.add(player.positionStream.listen((p) {
      position = p;
      notifyListeners();
    }));
    _subs.add(player.playerStateStream.listen((s) {
      playing = s.playing && s.processingState != ProcessingState.completed;
      if (s.processingState == ProcessingState.completed) {
        unawaited(player.pause());
        unawaited(player.seek(Duration.zero));
      }
      notifyListeners();
    }));
    _subs.add(player.durationStream.listen((d) {
      if (d != null) {
        duration = d;
        notifyListeners();
      }
    }));
  }

  Future<void> _openVideo(String path) async {
    final controller = VideoPlayerController.file(File(path));
    _video = controller;
    await controller.initialize();
    duration = controller.value.duration;
    controller.addListener(() {
      final v = controller.value;
      position = v.position;
      playing = v.isPlaying;
      if (v.hasError) error = v.errorDescription;
      notifyListeners();
    });
  }

  Future<void> toggle() async {
    if (playing) {
      await (_audio?.pause() ?? _video?.pause());
    } else {
      // Not awaited for just_audio: play() completes when playback stops.
      if (_audio != null) {
        unawaited(_audio!.play());
      } else {
        await _video?.play();
      }
    }
  }

  Future<void> seek(Duration to) async {
    final clamped = to < Duration.zero ? Duration.zero : (duration > Duration.zero && to > duration ? duration : to);
    position = clamped;
    notifyListeners();
    await (_audio?.seek(clamped) ?? _video?.seekTo(clamped));
  }

  Future<void> skip(Duration by) => seek(position + by);

  Future<void> setSpeed(double value) async {
    speed = value;
    notifyListeners();
    await (_audio?.setSpeed(value) ?? _video?.setPlaybackSpeed(value));
  }

  /// Starts playback at [ms] (used by "tap a segment").
  Future<void> playFrom(int ms) async {
    await seek(Duration(milliseconds: ms));
    if (!playing) await toggle();
  }

  @override
  void dispose() {
    for (final s in _subs) {
      s.cancel();
    }
    _audio?.dispose();
    _video?.dispose();
    super.dispose();
  }
}

/// Bottom bar: seek slider, times, -10 s / play / +10 s and speed.
class PlayerBar extends StatelessWidget {
  const PlayerBar({super.key, required this.controller});
  final PlaybackController controller;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Material(
      elevation: 3,
      color: theme.colorScheme.surfaceContainer,
      child: SafeArea(
        top: false,
        child: ListenableBuilder(
          listenable: controller,
          builder: (context, _) {
            final c = controller;
            if (c.error != null) {
              return Padding(
                padding: const EdgeInsets.all(UiConstants.fieldGap),
                child: Text(c.error!, style: TextStyle(color: theme.colorScheme.error)),
              );
            }
            final max = c.duration.inMilliseconds.toDouble();
            final value = c.position.inMilliseconds.clamp(0, max <= 0 ? 0 : max).toDouble();
            return Padding(
              padding: const EdgeInsets.fromLTRB(LayoutConstants.gap, LayoutConstants.smallGap, LayoutConstants.gap, 0),
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                Slider(
                  value: value,
                  max: max <= 0 ? 1 : max,
                  onChanged: max <= 0 ? null : (v) => c.seek(Duration(milliseconds: v.round())),
                  semanticFormatterCallback: (v) => formatTimestamp(v.round()),
                ),
                Row(children: [
                  const SizedBox(width: LayoutConstants.gap),
                  Text(formatTimestamp(c.position.inMilliseconds), style: theme.textTheme.labelMedium),
                  const Spacer(),
                  IconButton(
                    tooltip: 'Back 10 seconds',
                    icon: const Icon(Icons.replay_10),
                    onPressed: () => c.skip(-PlayerConstants.skip),
                  ),
                  IconButton.filled(
                    tooltip: c.playing ? 'Pause' : 'Play',
                    iconSize: 32,
                    icon: Icon(c.playing ? Icons.pause : Icons.play_arrow),
                    onPressed: c.toggle,
                  ),
                  IconButton(
                    tooltip: 'Forward 10 seconds',
                    icon: const Icon(Icons.forward_10),
                    onPressed: () => c.skip(PlayerConstants.skip),
                  ),
                  const Spacer(),
                  PopupMenuButton<double>(
                    tooltip: 'Playback speed',
                    initialValue: c.speed,
                    onSelected: c.setSpeed,
                    itemBuilder: (_) => [
                      for (final s in PlayerConstants.speeds) PopupMenuItem(value: s, child: Text('${s}x')),
                    ],
                    child: Padding(
                      padding: const EdgeInsets.all(LayoutConstants.gap),
                      child: Text('${c.speed}x', style: theme.textTheme.labelLarge),
                    ),
                  ),
                  Text(formatTimestamp(c.duration.inMilliseconds), style: theme.textTheme.labelMedium),
                  const SizedBox(width: LayoutConstants.gap),
                ]),
              ]),
            );
          },
        ),
      ),
    );
  }
}

/// The video picture (only for kept originals), tap to play/pause.
class VideoView extends StatelessWidget {
  const VideoView({super.key, required this.controller});
  final PlaybackController controller;

  @override
  Widget build(BuildContext context) {
    final video = controller.video;
    if (video == null || !video.value.isInitialized) return const SizedBox.shrink();
    final maxHeight = MediaQuery.sizeOf(context).height * 0.3;
    return ConstrainedBox(
      constraints: BoxConstraints(maxHeight: maxHeight),
      child: GestureDetector(
        onTap: controller.toggle,
        child: Container(
          color: Colors.black,
          alignment: Alignment.center,
          child: AspectRatio(aspectRatio: video.value.aspectRatio, child: VideoPlayer(video)),
        ),
      ),
    );
  }
}
