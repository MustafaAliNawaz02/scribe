import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../models/enums.dart';
import '../../providers/db_providers.dart';
import '../../utils/constants.dart';
import '../../utils/formatters.dart';

/// Bare transcript view: status, progress and timestamped segments.
class TranscriptDetailScreen extends ConsumerWidget {
  const TranscriptDetailScreen({super.key, required this.id});
  final String id;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final repo = ref.watch(transcriptRepositoryProvider);
    return StreamBuilder(
      stream: repo.watchById(id),
      builder: (context, snap) {
        final t = snap.data;
        if (t == null) return const Scaffold(body: Center(child: CircularProgressIndicator()));
        return Scaffold(
          appBar: AppBar(title: Text(t.title)),
          body: Column(children: [
            ListTile(
              title: Text('${t.status.name}${t.statusMessage == null ? '' : ' · ${t.statusMessage}'}'),
              subtitle: t.status == TranscriptStatus.done ? Text('${t.wordCount} words') : LinearProgressIndicator(value: t.progress),
            ),
            Expanded(
              child: StreamBuilder(
                stream: repo.watchSegments(id),
                builder: (context, segs) => ListView(
                  padding: const EdgeInsets.all(UiConstants.fieldGap),
                  children: [
                    for (final s in segs.data ?? const [])
                      Text('[${formatTimestamp(s.startMs)}] ${s.text}'),
                  ],
                ),
              ),
            ),
          ]),
        );
      },
    );
  }
}
