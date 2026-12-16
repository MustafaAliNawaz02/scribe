import 'package:home_widget/home_widget.dart';

import '../models/enums.dart';
import '../models/transcript.dart';
import '../utils/constants.dart';
import '../utils/formatters.dart';
import '../utils/logger.dart';

/// Keeps the Android home-screen widget (ScribeWidgetProvider.kt) in step with
/// the library, and turns widget taps into app routes.
class WidgetSyncService {
  static const _tag = 'WidgetSync';
  static const _provider = 'ScribeWidgetProvider';

  String? _last;

  /// Pushes the summary for [all] (newest first). Skips if nothing changed.
  Future<void> push(List<Transcript> all) async {
    final data = summarize(all, DateTime.now());
    final key = data.values.join('|');
    if (key == _last) return;
    _last = key;
    try {
      for (final e in data.entries) {
        await HomeWidget.saveWidgetData<String>(e.key, e.value);
      }
      await HomeWidget.updateWidget(androidName: _provider);
    } catch (e) {
      Log.e(_tag, 'Widget update failed', e);
    }
  }

  /// Clears the widget back to its signed-out text.
  Future<void> clear() => push(const []);

  /// Route the app was opened with from the widget, if any.
  Future<String?> initialRoute() async =>
      routeOf(await HomeWidget.initiallyLaunchedFromHomeWidget());

  /// Routes from widget taps while the app is running.
  Stream<String> get taps =>
      HomeWidget.widgetClicked.map(routeOf).where((r) => r != null).cast<String>();

  static String? routeOf(Uri? uri) {
    final route = uri?.queryParameters['route'];
    return route != null && route.startsWith('/') ? route : null;
  }

  /// Widget text for a list of transcripts (newest first).
  static Map<String, String> summarize(List<Transcript> all, DateTime now) {
    final weekAgo = now.subtract(const Duration(days: 7)).millisecondsSinceEpoch;
    final week = all.where((t) => t.status == TranscriptStatus.done && t.createdAt >= weekAgo).toList();
    final weekMs = week.fold<int>(0, (s, t) => s + (t.durationMs ?? 0));
    final weekText = week.isEmpty
        ? 'Nothing this week'
        : '${week.length} this week · ${formatDuration(weekMs)}';

    const finished = {TranscriptStatus.done, TranscriptStatus.failed, TranscriptStatus.cancelled};
    final active = all.where((t) => !finished.contains(t.status)).firstOrNull;
    if (active != null) {
      return {
        'week': weekText,
        'label': 'TRANSCRIBING',
        'title': active.title,
        'sub': '${(active.progress * 100).round()}% · tap to follow along',
        'route': Routes.transcript(active.id),
      };
    }
    final latest = all.where((t) => t.status == TranscriptStatus.done).firstOrNull;
    if (latest == null) {
      return {
        'week': weekText,
        'label': 'GET STARTED',
        'title': 'No transcripts yet',
        'sub': 'Record a lecture or import a file',
        'route': Routes.library,
      };
    }
    return {
      'week': weekText,
      'label': 'LATEST',
      'title': latest.title,
      'sub': '${timeAgo(latest.createdAt, now)} · ${formatDuration(latest.durationMs)} · ${latest.wordCount} words',
      'route': Routes.transcript(latest.id),
    };
  }

  static String timeAgo(int ms, DateTime now) {
    final d = now.difference(DateTime.fromMillisecondsSinceEpoch(ms));
    if (d.inMinutes < 1) return 'just now';
    if (d.inHours < 1) return '${d.inMinutes}m ago';
    if (d.inDays < 1) return '${d.inHours}h ago';
    if (d.inDays == 1) return 'yesterday';
    return '${d.inDays}d ago';
  }
}
