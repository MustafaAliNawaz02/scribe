import 'dart:async';

import 'package:receive_sharing_intent/receive_sharing_intent.dart';

import '../utils/logger.dart';

/// Audio/video files shared into Scribe from other apps (WhatsApp, Drive...).
/// The manifest's ACTION_SEND filters deliver them; this hands the path on.
class ShareIntakeService {
  static const _tag = 'ShareIntake';
  StreamSubscription<List<SharedMediaFile>>? _sub;

  /// Calls [onFile] for a file shared at cold start and for later shares.
  /// Only started once a user is signed in, so a share received before login
  /// waits in the plugin until then.
  Future<void> start(void Function(String path) onFile) async {
    final intake = ReceiveSharingIntent.instance;
    try {
      final initial = await intake.getInitialMedia();
      if (initial.isNotEmpty) onFile(initial.first.path);
      await intake.reset();
    } catch (e, st) {
      Log.e(_tag, 'Initial share failed', e, st);
    }
    _sub = intake.getMediaStream().listen(
      (files) {
        if (files.isNotEmpty) onFile(files.first.path);
      },
      onError: (Object e) => Log.e(_tag, 'Share stream error', e),
    );
  }

  Future<void> stop() async {
    await _sub?.cancel();
    _sub = null;
  }
}
