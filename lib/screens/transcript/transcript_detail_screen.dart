import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../models/segment.dart';
import '../../models/transcript.dart';
import '../../providers/auth_providers.dart';
import '../../providers/db_providers.dart';
import '../../providers/job_providers.dart';
import '../../providers/transcript_providers.dart';
import '../../utils/constants.dart';
import '../../utils/error_mapper.dart';
import '../../utils/formatters.dart';
import '../../utils/segment_utils.dart';
import '../../widgets/dialogs.dart';
import '../../widgets/empty_state.dart';
import '../../widgets/transcript_actions.dart';
import '../../widgets/transcript_card.dart';
import 'export_sheet.dart';
import 'info_tab.dart';
import 'photos_tab.dart';
import 'playback.dart';

/// Transcript / Photos / Info tabs with a player synced to the transcript.
class TranscriptDetailScreen extends ConsumerStatefulWidget {
  const TranscriptDetailScreen({super.key, required this.id, this.startAtMs});
  final String id;

  /// Opened from a search hit: seek and scroll here.
  final int? startAtMs;

  @override
  ConsumerState<TranscriptDetailScreen> createState() => _TranscriptDetailScreenState();
}

class _TranscriptDetailScreenState extends ConsumerState<TranscriptDetailScreen> {
  PlaybackController? _player;
  bool _playerOpened = false;
  bool _deleted = false;

  @override
  void dispose() {
    _player?.dispose();
    super.dispose();
  }

  /// Opens the media once the transcript has an audio file.
  Future<void> _ensurePlayer(Transcript t) async {
    if (_playerOpened || t.audioPath == null) return;
    _playerOpened = true;
    final p = await PlaybackController.open(videoPath: t.isVideo ? t.originalMediaPath : null, audioPath: t.audioPath);
    if (!mounted) {
      p?.dispose();
      return;
    }
    if (p != null && widget.startAtMs != null) await p.seek(Duration(milliseconds: widget.startAtMs!));
    setState(() => _player = p);
  }

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(transcriptProvider(widget.id));
    return async.when(
      loading: () => Scaffold(appBar: AppBar(), body: const Center(child: CircularProgressIndicator())),
      error: (e, _) => Scaffold(appBar: AppBar(), body: ErrorView(message: friendlyError(e))),
      data: (t) {
        if (t == null) {
          return Scaffold(
            appBar: AppBar(),
            body: EmptyState(
              icon: Icons.delete_outline,
              title: _deleted ? 'Deleted' : 'Transcript not found',
              actionLabel: 'Back',
              onAction: () => context.pop(),
            ),
          );
        }
        if (t.status == TranscriptStatus.done) unawaited(_ensurePlayer(t));
        return DefaultTabController(
          length: 3,
          child: Scaffold(
            appBar: AppBar(
              title: GestureDetector(
                onTap: () => renameTranscript(context, ref, t),
                child: Text(t.title, overflow: TextOverflow.ellipsis),
              ),
              actions: [
                IconButton(
                  tooltip: t.isFavorite ? 'Remove from favourites' : 'Add to favourites',
                  icon: Icon(t.isFavorite ? Icons.star : Icons.star_border),
                  onPressed: () => ref.read(transcriptRepositoryProvider).setFavorite(t.id, !t.isFavorite),
                ),
                if (t.status == TranscriptStatus.done)
                  IconButton(
                    tooltip: 'Export or share',
                    icon: const Icon(Icons.ios_share),
                    onPressed: () => showExportSheet(context, ref, t),
                  ),
                IconButton(
                  tooltip: 'More',
                  icon: const Icon(Icons.more_vert),
                  onPressed: () => showTranscriptActions(context, ref, t, onDeleted: () {
                    _deleted = true;
                    if (context.mounted) context.pop();
                  }),
                ),
              ],
              bottom: const TabBar(tabs: [
                Tab(text: 'Transcript'),
                Tab(text: 'Photos'),
                Tab(text: 'Info'),
              ]),
            ),
            floatingActionButton: t.status == TranscriptStatus.done
                ? FloatingActionButton.extended(
                    heroTag: 'send-to-ai',
                    onPressed: () => showSendToAiSheet(context, ref, t),
                    icon: const Icon(Icons.auto_awesome),
                    label: const Text('Send to AI'),
                  )
                : null,
            body: TabBarView(children: [
              _TranscriptTab(transcript: t, player: _player, startAtMs: widget.startAtMs),
              PhotosTab(transcriptId: t.id),
              InfoTab(transcript: t),
            ]),
            bottomNavigationBar: _player == null ? null : PlayerBar(controller: _player!),
          ),
        );
      },
    );
  }
}

class _TranscriptTab extends ConsumerStatefulWidget {
  const _TranscriptTab({required this.transcript, required this.player, this.startAtMs});
  final Transcript transcript;
  final PlaybackController? player;
  final int? startAtMs;

  @override
  ConsumerState<_TranscriptTab> createState() => _TranscriptTabState();
}

class _TranscriptTabState extends ConsumerState<_TranscriptTab> with AutomaticKeepAliveClientMixin {
  final _scroll = ScrollController();
  final _keys = <int, GlobalKey>{};
  final _find = TextEditingController();
  bool _finding = false;
  List<int> _matches = const [];
  int _matchIndex = 0;
  int _current = -1;
  bool _didInitialScroll = false;
  bool _userScrolling = false;
  Timer? _resumeFollow;
  List<Segment> _segments = const [];

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    widget.player?.addListener(_onTick);
  }

  @override
  void didUpdateWidget(covariant _TranscriptTab old) {
    super.didUpdateWidget(old);
    if (old.player != widget.player) {
      old.player?.removeListener(_onTick);
      widget.player?.addListener(_onTick);
    }
  }

  @override
  void dispose() {
    widget.player?.removeListener(_onTick);
    _resumeFollow?.cancel();
    _scroll.dispose();
    _find.dispose();
    super.dispose();
  }

  void _onTick() {
    final p = widget.player;
    if (p == null || _segments.isEmpty) return;
    final i = segmentIndexAt(_segments, p.position.inMilliseconds);
    if (i == _current) return;
    setState(() => _current = i);
    final follow = ref.read(settingsServiceProvider).autoScrollTranscript;
    if (follow && p.playing && !_userScrolling && !_finding && i >= 0) _scrollTo(i);
  }

  /// Scrolls so segment [i] is in view. Off-screen rows have no context yet,
  /// so jump to an estimated offset first, then refine.
  void _scrollTo(int i, {bool animate = true}) {
    final ctx = _keys[i]?.currentContext;
    if (ctx != null) {
      Scrollable.ensureVisible(ctx,
          alignment: 0.3, duration: animate ? const Duration(milliseconds: 250) : Duration.zero);
      return;
    }
    if (!_scroll.hasClients || _segments.isEmpty) return;
    final max = _scroll.position.maxScrollExtent;
    _scroll.jumpTo((max * i / _segments.length).clamp(0, max));
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final c = _keys[i]?.currentContext;
      if (c != null) Scrollable.ensureVisible(c, alignment: 0.3);
    });
  }

  void _runFind(String q) {
    final needle = q.trim().toLowerCase();
    final matches = needle.isEmpty
        ? <int>[]
        : [
            for (var i = 0; i < _segments.length; i++)
              if (_segments[i].text.toLowerCase().contains(needle)) i,
          ];
    setState(() {
      _matches = matches;
      _matchIndex = 0;
    });
    if (matches.isNotEmpty) _scrollTo(matches.first);
  }

  void _step(int delta) {
    if (_matches.isEmpty) return;
    setState(() => _matchIndex = (_matchIndex + delta) % _matches.length);
    _scrollTo(_matches[_matchIndex]);
  }

  Future<void> _edit(Segment s) async {
    final text = await textInputDialog(context,
        title: 'Edit at ${formatTimestamp(s.startMs)}',
        initial: s.text,
        maxLines: 8,
        maxLength: 2000,
        validator: (v) => (v ?? '').trim().isEmpty ? 'Text cannot be empty' : null);
    if (text == null || text == s.text || !mounted) return;
    try {
      await ref.read(transcriptRepositoryProvider).editSegment(s.transcriptId, s.id!, text);
      if (mounted) showSnack(context, 'Saved');
    } catch (e) {
      if (mounted) showSnack(context, friendlyError(e));
    }
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final t = widget.transcript;
    if (t.status != TranscriptStatus.done) return _JobStatus(transcript: t);

    final segAsync = ref.watch(segmentsProvider(t.id));
    final settings = ref.watch(settingsServiceProvider);
    final showTimes = settings.showTimestamps;
    return segAsync.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (e, _) => ErrorView(message: friendlyError(e)),
      data: (segs) {
        _segments = segs;
        if (segs.isEmpty) {
          return const EmptyState(
            icon: Icons.hearing_disabled,
            title: 'No speech found',
            message: 'The recording finished but no words were recognised.',
          );
        }
        if (!_didInitialScroll && widget.startAtMs != null) {
          _didInitialScroll = true;
          final i = segmentIndexAt(segs, widget.startAtMs!);
          WidgetsBinding.instance.addPostFrameCallback((_) {
            setState(() => _current = i);
            _scrollTo(i < 0 ? 0 : i, animate: false);
          });
        }
        final needle = _find.text.trim();
        return Column(children: [
          _FindBar(
            open: _finding,
            controller: _find,
            matchLabel: needle.isEmpty
                ? ''
                : _matches.isEmpty
                    ? 'No matches'
                    : '${_matchIndex + 1} of ${_matches.length}',
            onOpen: () => setState(() => _finding = true),
            onClose: () {
              _find.clear();
              setState(() {
                _finding = false;
                _matches = const [];
              });
            },
            onChanged: _runFind,
            onNext: () => _step(1),
            onPrevious: () => _step(-1),
            words: t.wordCount,
          ),
          Expanded(
            child: NotificationListener<UserScrollNotification>(
              onNotification: (n) {
                // Pause follow-along while the user scrolls by hand.
                _userScrolling = true;
                _resumeFollow?.cancel();
                _resumeFollow = Timer(const Duration(seconds: 4), () => _userScrolling = false);
                return false;
              },
              child: SelectionArea(
                child: ListView.builder(
                  controller: _scroll,
                  padding: const EdgeInsets.fromLTRB(UiConstants.fieldGap, 0, UiConstants.fieldGap, 96),
                  itemCount: segs.length,
                  itemBuilder: (context, i) {
                    final s = segs[i];
                    final key = _keys.putIfAbsent(i, GlobalKey.new);
                    final isMatch = _matches.isNotEmpty && _matches[_matchIndex] == i;
                    return _SegmentTile(
                      key: key,
                      segment: s,
                      showTime: showTimes,
                      active: i == _current,
                      focused: isMatch,
                      needle: needle,
                      onTap: widget.player == null ? null : () => widget.player!.playFrom(s.startMs),
                      onLongPress: () => _edit(s),
                    );
                  },
                ),
              ),
            ),
          ),
        ]);
      },
    );
  }
}

class _FindBar extends StatelessWidget {
  const _FindBar({
    required this.open,
    required this.controller,
    required this.matchLabel,
    required this.onOpen,
    required this.onClose,
    required this.onChanged,
    required this.onNext,
    required this.onPrevious,
    required this.words,
  });

  final bool open;
  final TextEditingController controller;
  final String matchLabel;
  final VoidCallback onOpen;
  final VoidCallback onClose;
  final ValueChanged<String> onChanged;
  final VoidCallback onNext;
  final VoidCallback onPrevious;
  final int words;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    if (!open) {
      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: UiConstants.fieldGap),
        child: Row(children: [
          Expanded(
            child: Text('$words words · tap a line to play, long-press to edit',
                style: theme.textTheme.bodySmall, maxLines: 1, overflow: TextOverflow.ellipsis),
          ),
          IconButton(tooltip: 'Find in transcript', icon: const Icon(Icons.search), onPressed: onOpen),
        ]),
      );
    }
    return Padding(
      padding: const EdgeInsets.fromLTRB(UiConstants.fieldGap, LayoutConstants.gap, LayoutConstants.smallGap, 0),
      child: Row(children: [
        Expanded(
          child: TextField(
            controller: controller,
            autofocus: true,
            textInputAction: TextInputAction.search,
            decoration: InputDecoration(
              isDense: true,
              hintText: 'Find in transcript',
              prefixIcon: const Icon(Icons.search),
              suffixText: matchLabel,
              border: const OutlineInputBorder(),
            ),
            onChanged: onChanged,
            onSubmitted: (_) => onNext(),
          ),
        ),
        IconButton(tooltip: 'Previous match', icon: const Icon(Icons.keyboard_arrow_up), onPressed: onPrevious),
        IconButton(tooltip: 'Next match', icon: const Icon(Icons.keyboard_arrow_down), onPressed: onNext),
        IconButton(tooltip: 'Close find', icon: const Icon(Icons.close), onPressed: onClose),
      ]),
    );
  }
}

class _SegmentTile extends StatelessWidget {
  const _SegmentTile({
    super.key,
    required this.segment,
    required this.showTime,
    required this.active,
    required this.focused,
    required this.needle,
    this.onTap,
    required this.onLongPress,
  });

  final Segment segment;
  final bool showTime;
  final bool active;
  final bool focused;
  final String needle;
  final VoidCallback? onTap;
  final VoidCallback onLongPress;

  /// Splits [text] around case-insensitive occurrences of [needle].
  static List<(String, bool)> split(String text, String needle) {
    if (needle.isEmpty) return [(text, false)];
    final lower = text.toLowerCase();
    final n = needle.toLowerCase();
    final out = <(String, bool)>[];
    var from = 0;
    while (true) {
      final i = lower.indexOf(n, from);
      if (i < 0) break;
      if (i > from) out.add((text.substring(from, i), false));
      out.add((text.substring(i, i + n.length), true));
      from = i + n.length;
    }
    if (from < text.length) out.add((text.substring(from), false));
    return out;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final s = segment;
    return Material(
      color: focused
          ? scheme.tertiaryContainer.withValues(alpha: 0.5)
          : active
              ? scheme.primaryContainer.withValues(alpha: 0.5)
              : Colors.transparent,
      borderRadius: BorderRadius.circular(LayoutConstants.gap),
      child: InkWell(
        borderRadius: BorderRadius.circular(LayoutConstants.gap),
        onTap: onTap,
        onLongPress: onLongPress,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: LayoutConstants.gap, horizontal: LayoutConstants.smallGap),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            if (showTime)
              SizedBox(
                width: 64,
                child: Text(formatTimestamp(s.startMs),
                    style: theme.textTheme.labelMedium?.copyWith(color: scheme.primary)),
              ),
            Expanded(
              child: Text.rich(
                TextSpan(style: theme.textTheme.bodyLarge, children: [
                  for (final (text, hit) in split(s.text, needle))
                    TextSpan(
                      text: text,
                      style: hit
                          ? TextStyle(backgroundColor: scheme.tertiaryContainer, color: scheme.onTertiaryContainer)
                          : null,
                    ),
                  if (s.edited)
                    TextSpan(text: '  (edited)', style: theme.textTheme.labelSmall?.copyWith(color: scheme.outline)),
                ]),
              ),
            ),
          ]),
        ),
      ),
    );
  }
}

/// Shown instead of the transcript while the job runs or after it failed.
class _JobStatus extends ConsumerWidget {
  const _JobStatus({required this.transcript});
  final Transcript transcript;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = transcript;
    final jobs = ref.read(jobServiceProvider);
    final failed = t.status == TranscriptStatus.failed || t.status == TranscriptStatus.cancelled;
    final theme = Theme.of(context);
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(UiConstants.pagePadding),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          if (failed)
            Icon(Icons.error_outline, size: 56, color: theme.colorScheme.error)
          else
            SizedBox.square(
              dimension: 72,
              child: CircularProgressIndicator(value: t.status == TranscriptStatus.queued ? null : t.progress),
            ),
          const SizedBox(height: UiConstants.fieldGap),
          StatusBadge(transcript: t),
          if (t.statusMessage != null) ...[
            const SizedBox(height: LayoutConstants.gap),
            Text(t.statusMessage!, textAlign: TextAlign.center, style: theme.textTheme.bodyMedium),
          ],
          if (t.chunkCount > 1) ...[
            const SizedBox(height: LayoutConstants.gap),
            Text('Part ${t.chunksDone} of ${t.chunkCount}', style: theme.textTheme.bodySmall),
          ],
          const SizedBox(height: UiConstants.fieldGap),
          if (!failed)
            const Text('You can leave this screen. You\'ll get a notification when it\'s ready.',
                textAlign: TextAlign.center),
          const SizedBox(height: UiConstants.fieldGap),
          if (failed)
            FilledButton.icon(onPressed: () => jobs.retry(t.id), icon: const Icon(Icons.refresh), label: const Text('Retry'))
          else
            OutlinedButton.icon(
              onPressed: () => jobs.cancel(t.id),
              icon: const Icon(Icons.stop_circle_outlined),
              label: const Text('Cancel'),
            ),
        ]),
      ),
    );
  }
}

/// Copies [text] and confirms with a snackbar.
Future<void> copyToClipboard(BuildContext context, String text, String what) async {
  await Clipboard.setData(ClipboardData(text: text));
  if (context.mounted) showSnack(context, '$what copied');
}
