import 'package:flutter_local_notifications/flutter_local_notifications.dart';

import '../utils/constants.dart';
import '../utils/logger.dart';

typedef NotificationTapHandler = void Function(String payload);

/// Local notifications for finished/failed jobs. (FCM is added in Phase 7.)
class NotificationService {
  NotificationService([FlutterLocalNotificationsPlugin? plugin])
      : _plugin = plugin ?? FlutterLocalNotificationsPlugin();

  static const _tag = 'NotificationService';
  final FlutterLocalNotificationsPlugin _plugin;
  NotificationTapHandler? onTap;
  int _nextId = 1000;

  Future<void> init() async {
    await _plugin.initialize(
      settings: const InitializationSettings(
        android: AndroidInitializationSettings('@mipmap/ic_launcher'),
      ),
      onDidReceiveNotificationResponse: (response) {
        final payload = response.payload;
        if (payload != null) onTap?.call(payload);
      },
    );
    await _plugin
        .resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>()
        ?.requestNotificationsPermission();
  }

  Future<void> showTranscriptReady(String transcriptId, String title) => _show(
        'Transcript ready',
        title,
        '${JobConstants.payloadTranscriptPrefix}$transcriptId',
      );

  Future<void> showTranscriptFailed(String transcriptId, String title, String reason) =>
      _show('Transcription failed: $title', reason,
          '${JobConstants.payloadTranscriptPrefix}$transcriptId');

  Future<void> _show(String title, String body, String payload) async {
    try {
      await _plugin.show(
        id: _nextId++,
        title: title,
        body: body,
        notificationDetails: const NotificationDetails(
          android: AndroidNotificationDetails(
            JobConstants.resultChannelId,
            JobConstants.resultChannelName,
            importance: Importance.high,
            priority: Priority.high,
          ),
        ),
        payload: payload,
      );
    } catch (e, st) {
      Log.e(_tag, 'Could not show notification', e, st);
    }
  }
}
