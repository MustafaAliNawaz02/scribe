import 'dart:async';
import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:permission_handler/permission_handler.dart';
import 'package:record/record.dart';
import 'package:uuid/uuid.dart';

import '../models/app_exception.dart';

/// Records speech as AAC-LC mono 16 kHz 48 kbps (.m4a).
class RecorderService {
  RecorderService(this.recordingsDir);

  /// Directory that receives the recordings (`<docs>/users/<uid>/recordings`).
  final Future<Directory> Function() recordingsDir;
  final AudioRecorder _recorder = AudioRecorder();
  String? _path;

  Future<PermissionStatus> micStatus() => Permission.microphone.status;

  Future<bool> requestMic() async => (await Permission.microphone.request()).isGranted;

  Future<void> start() async {
    if (!await _recorder.hasPermission()) {
      throw const ValidationException('Microphone permission is needed to record');
    }
    final dir = await recordingsDir();
    await dir.create(recursive: true);
    _path = p.join(dir.path, '${const Uuid().v4()}.m4a');
    await _recorder.start(
      const RecordConfig(
        encoder: AudioEncoder.aacLc,
        sampleRate: 16000,
        numChannels: 1,
        bitRate: 48000,
      ),
      path: _path!,
    );
  }

  Future<void> pause() => _recorder.pause();
  Future<void> resume() => _recorder.resume();

  /// Returns the finished file, or null if nothing was recorded.
  Future<File?> stop() async {
    final path = await _recorder.stop();
    _path = null;
    return path == null ? null : File(path);
  }

  /// Stops and deletes the partial file.
  Future<void> discard() async {
    final path = await _recorder.stop() ?? _path;
    _path = null;
    if (path != null && File(path).existsSync()) File(path).deleteSync();
  }

  /// Level in dB (about -60..0) every 100 ms for the waveform.
  Stream<double> amplitude() =>
      _recorder.onAmplitudeChanged(const Duration(milliseconds: 100)).map((a) => a.current);

  Future<bool> get isRecording => _recorder.isRecording();

  Future<void> dispose() => _recorder.dispose();
}
