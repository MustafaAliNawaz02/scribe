import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../../models/app_exception.dart';
import '../../services/groq_service.dart';
import '../../services/media_processing_service.dart';
import '../../utils/constants.dart';
import '../../utils/hallucination_filter.dart';
import '../../utils/logger.dart';

/// TEMPORARY Phase 1 screen: pick file -> compress -> split -> transcribe.
/// Removed in Phase 8.
class SpikeScreen extends StatefulWidget {
  const SpikeScreen({super.key});

  @override
  State<SpikeScreen> createState() => _SpikeScreenState();
}

class _SpikeScreenState extends State<SpikeScreen> {
  static const _tag = 'Spike';
  static const _languages = ['auto', 'en', 'ur'];

  final _media = MediaProcessingService();
  final _groq = GroqService();
  final _log = <String>[];
  final _segments = <String>[];
  String _language = 'auto';
  final _samples = <String>[];
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _loadSamples();
  }

  void _say(String line) {
    Log.i(_tag, line);
    if (mounted) setState(() => _log.add(line));
  }

  String _fmt(int ms) {
    final d = Duration(milliseconds: ms);
    String two(int n) => n.toString().padLeft(2, '0');
    return '${two(d.inHours)}:${two(d.inMinutes % 60)}:${two(d.inSeconds % 60)}';
  }

  Future<void> _testKey() async {
    try {
      final models = await _groq.listModels();
      final hasWhisper =
          models.any((m) => m.id == GroqConstants.whisperModel);
      _say('Key OK, ${models.length} models, whisper listed: $hasWhisper');
    } on AppException catch (e) {
      _say('Key test failed: ${e.message}');
    }
  }

  /// Test files pushed with adb into the app's external files folder.
  Future<void> _loadSamples() async {
    final dir = await getExternalStorageDirectory();
    if (dir == null || !mounted) return;
    setState(() => _samples
      ..clear()
      ..addAll(dir.listSync().whereType<File>().map((f) => f.path)));
  }

  Future<void> _pickAndRun() async {
    final picked = await FilePicker.pickFile();
    final path = picked?.path;
    if (path != null) await _run(path);
  }

  Future<void> _run(String path) async {
    setState(() {
      _busy = true;
      _log.clear();
      _segments.clear();
    });
    final total = Stopwatch()..start();
    try {
      final tmp = await getTemporaryDirectory();
      final work = Directory(p.join(tmp.path, 'spike'))..createSync(recursive: true);
      _say('File: ${p.basename(path)} (${(File(path).lengthSync() / 1e6).toStringAsFixed(1)} MB)');

      final info = await _media.probe(path);
      _say('Duration ${_fmt(info.durationMs)}, video: ${info.hasVideo}');

      final out = File(p.join(work.path, 'audio.ogg'));
      var sw = Stopwatch()..start();
      await _media.compress(path, out.path, durationMs: info.durationMs);
      _say('Compressed in ${sw.elapsed.inSeconds}s -> ${(out.lengthSync() / 1e6).toStringAsFixed(1)} MB');

      sw = Stopwatch()..start();
      final chunks = await _media.split(out, Directory(p.join(work.path, 'chunks')),
          durationMs: info.durationMs);
      _say('Split into ${chunks.length} chunk(s) in ${sw.elapsed.inSeconds}s; '
          'offsets: ${chunks.map((c) => _fmt(c.offsetMs)).join(', ')}');

      var previousTail = '';
      for (var i = 0; i < chunks.length; i++) {
        sw = Stopwatch()..start();
        final result = await _groq.transcribe(
          chunks[i].file,
          language: _language,
          prompt: previousTail,
        );
        final kept = filterHallucinations(result.segments);
        _say('Chunk ${i + 1}/${chunks.length}: ${result.segments.length} segments '
            '(${kept.length} kept), lang=${result.language}, ${sw.elapsed.inSeconds}s');
        for (final s in kept) {
          final startMs = chunks[i].offsetMs + (s.start * 1000).round();
          _segments.add('[${_fmt(startMs)}] ${s.text.trim()}');
        }
        if (kept.isNotEmpty) {
          final text = kept.map((s) => s.text.trim()).join(' ');
          previousTail = text.length > GroqConstants.contextTailChars
              ? text.substring(text.length - GroqConstants.contextTailChars)
              : text;
        }
        if (mounted) setState(() {});
      }
      _say('DONE in ${total.elapsed.inSeconds}s total');
    } on AppException catch (e) {
      _say('ERROR: ${e.message}');
    } catch (e, st) {
      Log.e(_tag, 'Unexpected', e, st);
      _say('ERROR: $e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Spike (debug)')),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(8),
            child: Wrap(
              spacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                DropdownButton<String>(
                  value: _language,
                  items: [
                    for (final l in _languages)
                      DropdownMenuItem(value: l, child: Text(l)),
                  ],
                  onChanged: _busy ? null : (v) => setState(() => _language = v!),
                ),
                FilledButton(
                    onPressed: _busy ? null : _pickAndRun, child: const Text('Pick & transcribe')),
                OutlinedButton(
                    onPressed: _busy ? null : _testKey, child: const Text('Test key')),
                for (final path in _samples)
                  ActionChip(
                    label: Text(p.basename(path)),
                    onPressed: _busy ? null : () => _run(path),
                  ),
                if (_busy) const CircularProgressIndicator(),
              ],
            ),
          ),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.all(8),
              children: [
                for (final l in _log) Text(l, style: const TextStyle(fontWeight: FontWeight.bold)),
                const Divider(),
                for (final s in _segments) Text(s),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
