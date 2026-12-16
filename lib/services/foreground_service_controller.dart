import 'package:flutter_foreground_task/flutter_foreground_task.dart';

import '../utils/constants.dart';
import '../utils/logger.dart';

/// Task handler that does nothing: the pipeline runs in the main isolate and
/// the service only keeps the process (and a wake lock) alive.
@pragma('vm:entry-point')
void foregroundStartCallback() {
  FlutterForegroundTask.setTaskHandler(_KeepAliveHandler());
}

class _KeepAliveHandler extends TaskHandler {
  @override
  Future<void> onStart(DateTime timestamp, TaskStarter starter) async {}

  @override
  void onRepeatEvent(DateTime timestamp) {}

  @override
  Future<void> onDestroy(DateTime timestamp, bool isTimeout) async {}
}

/// Starts/updates/stops the Android foreground service while jobs are queued.
class ForegroundServiceController {
  static const _tag = 'ForegroundService';
  bool _initialised = false;

  /// Call once in main(), before runApp.
  static void initCommunicationPort() => FlutterForegroundTask.initCommunicationPort();

  void _init() {
    if (_initialised) return;
    FlutterForegroundTask.init(
      androidNotificationOptions: AndroidNotificationOptions(
        channelId: JobConstants.foregroundChannelId,
        channelName: JobConstants.foregroundChannelName,
        channelDescription: 'Shown while a recording is being transcribed.',
        onlyAlertOnce: true,
      ),
      iosNotificationOptions: const IOSNotificationOptions(),
      foregroundTaskOptions: ForegroundTaskOptions(
        eventAction: ForegroundTaskEventAction.nothing(),
        allowWakeLock: true,
        allowWifiLock: true,
      ),
    );
    _initialised = true;
  }

  /// Starts the service, or updates its notification text if already running.
  Future<void> show(String text) async {
    try {
      _init();
      if (await FlutterForegroundTask.isRunningService) {
        await FlutterForegroundTask.updateService(
            notificationTitle: 'Scribe', notificationText: text);
      } else {
        await FlutterForegroundTask.startService(
          serviceId: JobConstants.foregroundServiceId,
          notificationTitle: 'Scribe',
          notificationText: text,
          callback: foregroundStartCallback,
        );
      }
    } catch (e, st) {
      // Never let a notification problem abort a transcription.
      Log.e(_tag, 'Could not start/update foreground service', e, st);
    }
  }

  Future<void> stop() async {
    try {
      if (await FlutterForegroundTask.isRunningService) {
        await FlutterForegroundTask.stopService();
      }
    } catch (e, st) {
      Log.e(_tag, 'Could not stop foreground service', e, st);
    }
  }
}
