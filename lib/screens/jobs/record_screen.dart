import 'dart:async';
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';
import 'package:path/path.dart' as p;
import 'package:permission_handler/permission_handler.dart';

import '../../models/enums.dart';
import '../../providers/auth_providers.dart';
import '../../providers/job_providers.dart';
import '../../services/recorder_service.dart';
import '../../utils/error_mapper.dart';
import '../../utils/formatters.dart';
import '../../utils/constants.dart';
import '../../widgets/dialogs.dart';

/// Bare recorder: timer, level, pause/resume, stop -> transcribes immediately.
class RecordScreen extends ConsumerStatefulWidget {
  const RecordScreen({super.key});

  @override
  ConsumerState<RecordScreen> createState() => _RecordScreenState();
}

class _RecordScreenState extends ConsumerState<RecordScreen> {
  late final RecorderService _rec;
  Timer? _ticker;
  StreamSubscription<double>? _levels;
  var _elapsed = Duration.zero;
  var _recording = false;
  var _paused = false;
  var _level = -60.0;

  @override
  void initState() {
    super.initState();
    final uid = ref.read(authStateProvider).value!.uid;
    _rec = RecorderService(() async {
      final docs = await getApplicationDocumentsDirectory();
      return Directory(p.join(docs.path, 'users', uid, 'recordings'));
    });
  }

  @override
  void dispose() {
    _ticker?.cancel();
    _levels?.cancel();
    _rec.discard().whenComplete(_rec.dispose);
    super.dispose();
  }

  void _snack(String m) => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(m)));

  Future<void> _start() async {
    try {
      if (!await _rec.requestMic()) {
        if (await Permission.microphone.isPermanentlyDenied) {
          await openAppSettings();
        }
        _snack('Microphone permission is needed');
        return;
      }
      await _rec.start();
      _levels = _rec.amplitude().listen((v) => setState(() => _level = v));
      _ticker = Timer.periodic(const Duration(seconds: 1), (_) {
        if (!_paused) setState(() => _elapsed += const Duration(seconds: 1));
      });
      setState(() => _recording = true);
    } catch (e) {
      _snack(friendlyError(e));
    }
  }

  Future<void> _togglePause() async {
    _paused ? await _rec.resume() : await _rec.pause();
    setState(() => _paused = !_paused);
  }

  Future<void> _stop() async {
    _ticker?.cancel();
    await _levels?.cancel();
    final file = await _rec.stop();
    if (file == null || !mounted) return;
    try {
      final now = DateTime.now();
      final title = 'Recording · ${now.day}/${now.month}/${now.year} '
          '${now.hour.toString().padLeft(2, '0')}:${now.minute.toString().padLeft(2, '0')}';
      final t = await ref.read(jobServiceProvider).createJob(
            sourcePath: file.path,
            originalFileName: p.basename(file.path),
            title: title,
            sourceType: SourceType.recording,
            language: ref.read(settingsServiceProvider).defaultLanguage,
          );
      if (!mounted) return;
      setState(() {
        _recording = false;
        _paused = false;
        _elapsed = Duration.zero;
        _level = -60;
      });
      // Record is a tab: open the transcript on top and come back to a fresh recorder.
      unawaited(context.push(Routes.transcript(t.id)));
    } catch (e) {
      _snack(friendlyError(e));
    }
  }

  Future<void> _cancel() async {
    final ok = await confirmDialog(context,
        title: 'Discard recording?', message: 'The audio recorded so far will be deleted.', confirmLabel: 'Discard');
    if (!ok) return;
    _ticker?.cancel();
    await _levels?.cancel();
    await _rec.discard();
    if (mounted) {
      setState(() {
        _recording = false;
        _paused = false;
        _elapsed = Duration.zero;
        _level = -60;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final level = ((_level + 60) / 60).clamp(0.0, 1.0);
    return Scaffold(
      appBar: AppBar(title: const Text('Record')),
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(UiConstants.pagePadding),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            // Pulsing mic: the ring grows with the input level.
            SizedBox.square(
              dimension: 180,
              child: Stack(alignment: Alignment.center, children: [
                AnimatedContainer(
                  duration: const Duration(milliseconds: 100),
                  width: 110 + 70 * (_recording && !_paused ? level : 0),
                  height: 110 + 70 * (_recording && !_paused ? level : 0),
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: theme.colorScheme.primary.withValues(alpha: 0.15),
                  ),
                ),
                CircleAvatar(
                  radius: 52,
                  backgroundColor: _recording ? theme.colorScheme.error : theme.colorScheme.primary,
                  child: Icon(_recording ? (_paused ? Icons.pause : Icons.mic) : Icons.mic_none,
                      size: 48, color: theme.colorScheme.onPrimary),
                ),
              ]),
            ),
            const SizedBox(height: UiConstants.fieldGap),
            Semantics(
              liveRegion: true,
              child: Text(formatTimestamp(_elapsed.inMilliseconds), style: theme.textTheme.displayMedium),
            ),
            Text(
              !_recording ? 'Lectures, meetings, voice notes' : (_paused ? 'Paused' : 'Recording…'),
              style: theme.textTheme.bodyMedium,
            ),
            const SizedBox(height: UiConstants.pagePadding),
            if (!_recording)
              FilledButton.icon(
                onPressed: _start,
                icon: const Icon(Icons.fiber_manual_record),
                label: const Text('Start recording'),
              )
            else
              Wrap(spacing: LayoutConstants.gap, runSpacing: LayoutConstants.gap, alignment: WrapAlignment.center, children: [
                OutlinedButton.icon(
                  onPressed: _cancel,
                  icon: const Icon(Icons.delete_outline),
                  label: const Text('Discard'),
                ),
                OutlinedButton.icon(
                  onPressed: _togglePause,
                  icon: Icon(_paused ? Icons.play_arrow : Icons.pause),
                  label: Text(_paused ? 'Resume' : 'Pause'),
                ),
                FilledButton.icon(
                  onPressed: _stop,
                  icon: const Icon(Icons.stop),
                  label: const Text('Stop & transcribe'),
                ),
              ]),
            const SizedBox(height: UiConstants.pagePadding),
            Text('Keep the phone near the speaker and keep Scribe open while recording.',
                textAlign: TextAlign.center, style: theme.textTheme.bodySmall),
          ]),
        ),
      ),
    );
  }
}
