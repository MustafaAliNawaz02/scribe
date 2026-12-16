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
      if (mounted) context.pushReplacement(Routes.transcript(t.id));
    } catch (e) {
      _snack(friendlyError(e));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Record')),
      body: Center(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Text(formatTimestamp(_elapsed.inMilliseconds), style: Theme.of(context).textTheme.displayMedium),
          const SizedBox(height: 12),
          SizedBox(
            width: 200,
            child: LinearProgressIndicator(value: ((_level + 60) / 60).clamp(0.0, 1.0)),
          ),
          const SizedBox(height: 24),
          if (!_recording)
            FilledButton(onPressed: _start, child: const Text('Start recording'))
          else
            Row(mainAxisSize: MainAxisSize.min, children: [
              OutlinedButton(onPressed: _togglePause, child: Text(_paused ? 'Resume' : 'Pause')),
              const SizedBox(width: 12),
              FilledButton(onPressed: _stop, child: const Text('Stop & transcribe')),
            ]),
        ]),
      ),
    );
  }
}
