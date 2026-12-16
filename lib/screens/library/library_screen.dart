import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../models/folder.dart';
import '../../models/library_query.dart';
import '../../models/search_result.dart';
import '../../models/transcript.dart';
import '../../providers/db_providers.dart';
import '../../providers/library_providers.dart';
import '../../utils/constants.dart';
import '../../utils/debouncer.dart';
import '../../utils/error_mapper.dart';
import '../../utils/formatters.dart';
import '../../widgets/empty_state.dart';
import '../../widgets/sync_badge.dart';
import '../../widgets/transcript_card.dart';

/// Search (full text across all transcripts), filters and sort.
class LibraryScreen extends ConsumerStatefulWidget {
  const LibraryScreen({super.key});

  @override
  ConsumerState<LibraryScreen> createState() => _LibraryScreenState();
}

class _LibraryScreenState extends ConsumerState<LibraryScreen> {
  late final _search = TextEditingController(text: ref.read(libraryQueryProvider).text);
  final _debounce = Debouncer(LayoutConstants.searchDebounce);

  @override
  void dispose() {
    _search.dispose();
    _debounce.dispose();
    super.dispose();
  }

  void _onSearch(String text) =>
      _debounce.run(() => ref.read(libraryQueryProvider.notifier).setText(text));

  static const _sortLabels = {
    SortOption.newest: 'Newest first',
    SortOption.oldest: 'Oldest first',
    SortOption.titleAsc: 'Title A–Z',
    SortOption.titleDesc: 'Title Z–A',
    SortOption.longest: 'Longest',
    SortOption.shortest: 'Shortest',
  };

  @override
  Widget build(BuildContext context) {
    final q = ref.watch(libraryQueryProvider);
    final notifier = ref.read(libraryQueryProvider.notifier);
    return Scaffold(
      appBar: AppBar(
        title: const Text('Library'),
        actions: [
          IconButton(
            tooltip: 'Folders',
            icon: const Icon(Icons.folder_outlined),
            onPressed: () => context.push(Routes.folders),
          ),
          PopupMenuButton<SortOption>(
            tooltip: 'Sort',
            icon: const Icon(Icons.sort),
            initialValue: q.sort,
            onSelected: (s) => notifier.set(q.copyWith(sort: s)),
            itemBuilder: (_) => [
              for (final e in _sortLabels.entries) PopupMenuItem(value: e.key, child: Text(e.value)),
            ],
          ),
          const SyncBadge(),
        ],
      ),
      floatingActionButton: FloatingActionButton(
        tooltip: 'New transcription',
        onPressed: () => context.push(Routes.newTranscription),
        child: const Icon(Icons.add),
      ),
      body: Column(children: [
        const OfflineBanner(),
        Padding(
          padding: const EdgeInsets.fromLTRB(
              UiConstants.fieldGap, LayoutConstants.gap, UiConstants.fieldGap, 0),
          child: SearchBar(
            controller: _search,
            hintText: 'Search titles and transcripts',
            leading: const Icon(Icons.search),
            trailing: [
              if (_search.text.isNotEmpty)
                IconButton(
                  tooltip: 'Clear search',
                  icon: const Icon(Icons.close),
                  onPressed: () {
                    _search.clear();
                    notifier.setText('');
                    setState(() {});
                  },
                ),
            ],
            onChanged: (v) {
              setState(() {});
              _onSearch(v);
            },
          ),
        ),
        const _FilterBar(),
        Expanded(child: q.hasText ? const _SearchResults() : const _PlainList()),
      ]),
    );
  }
}

/// Horizontal row of filter chips + "Clear all".
class _FilterBar extends ConsumerWidget {
  const _FilterBar();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final q = ref.watch(libraryQueryProvider);
    final notifier = ref.read(libraryQueryProvider.notifier);
    final folders = ref.watch(foldersStreamProvider).value ?? const <Folder>[];
    final tags = ref.watch(allTagsProvider).value ?? const <String>[];
    final folderCount = q.folderIds.length + (q.includeNoFolder ? 1 : 0);
    final range = q.range;
    final fmt = DateFormat('d MMM');

    return SizedBox(
      height: 56,
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: UiConstants.fieldGap, vertical: LayoutConstants.gap),
        children: [
          if (q.activeFilterCount > 0) ...[
            ActionChip(
              avatar: const Icon(Icons.filter_alt_off, size: 18),
              label: Text('Clear all (${q.activeFilterCount})'),
              onPressed: notifier.clearFilters,
            ),
            const SizedBox(width: LayoutConstants.gap),
          ],
          FilterChip(
            label: const Text('Favourites'),
            selected: q.favoritesOnly,
            onSelected: (v) => notifier.set(q.copyWith(favoritesOnly: v)),
          ),
          const SizedBox(width: LayoutConstants.gap),
          FilterChip(
            label: Text(folderCount == 0 ? 'Folder' : 'Folder ($folderCount)'),
            selected: folderCount > 0,
            onSelected: (_) => _pickFolders(context, ref, folders),
          ),
          const SizedBox(width: LayoutConstants.gap),
          if (tags.isNotEmpty) ...[
            FilterChip(
              label: Text(q.tags.isEmpty ? 'Tags' : 'Tags (${q.tags.length})'),
              selected: q.tags.isNotEmpty,
              onSelected: (_) => _pickSet<String>(
                context,
                title: 'Tags',
                options: {for (final t in tags) t: t},
                selected: q.tags,
                onDone: (s) => notifier.set(ref.read(libraryQueryProvider).copyWith(tags: s)),
              ),
            ),
            const SizedBox(width: LayoutConstants.gap),
          ],
          FilterChip(
            label: Text(q.types.isEmpty ? 'Type' : 'Type (${q.types.length})'),
            selected: q.types.isNotEmpty,
            onSelected: (_) => _pickSet<SourceType>(
              context,
              title: 'Type',
              options: const {
                SourceType.audioFile: 'Audio file',
                SourceType.videoFile: 'Video file',
                SourceType.recording: 'Recording',
                SourceType.shared: 'Shared from another app',
              },
              selected: q.types,
              onDone: (s) => notifier.set(ref.read(libraryQueryProvider).copyWith(types: s)),
            ),
          ),
          const SizedBox(width: LayoutConstants.gap),
          FilterChip(
            label: Text(q.statuses.isEmpty ? 'Status' : 'Status (${q.statuses.length})'),
            selected: q.statuses.isNotEmpty,
            onSelected: (_) => _pickSet<StatusGroup>(
              context,
              title: 'Status',
              options: const {
                StatusGroup.done: 'Done',
                StatusGroup.inProgress: 'In progress',
                StatusGroup.failed: 'Failed or cancelled',
              },
              selected: q.statuses,
              onDone: (s) => notifier.set(ref.read(libraryQueryProvider).copyWith(statuses: s)),
            ),
          ),
          const SizedBox(width: LayoutConstants.gap),
          FilterChip(
            label: Text(range == null ? 'Date' : '${fmt.format(range.start)} – ${fmt.format(range.end)}'),
            selected: range != null,
            onSelected: (_) async {
              if (range != null) {
                notifier.set(q.copyWith(clearRange: true));
                return;
              }
              final now = DateTime.now();
              final picked = await showDateRangePicker(
                context: context,
                firstDate: DateTime(2020),
                lastDate: now,
              );
              if (picked == null) return;
              final end = DateTime(picked.end.year, picked.end.month, picked.end.day, 23, 59, 59);
              notifier.set(ref.read(libraryQueryProvider).copyWith(range: (start: picked.start, end: end)));
            },
          ),
        ],
      ),
    );
  }

  Future<void> _pickFolders(BuildContext context, WidgetRef ref, List<Folder> folders) async {
    final q = ref.read(libraryQueryProvider);
    const none = '\u0000none';
    await _pickSet<String>(
      context,
      title: 'Folder',
      options: {none: 'No folder', for (final f in folders) f.id: f.name},
      selected: {...q.folderIds, if (q.includeNoFolder) none},
      onDone: (s) => ref.read(libraryQueryProvider.notifier).set(ref
          .read(libraryQueryProvider)
          .copyWith(folderIds: s.where((id) => id != none).toSet(), includeNoFolder: s.contains(none))),
    );
  }

  /// Bottom sheet of checkboxes; calls [onDone] with the new selection.
  Future<void> _pickSet<T>(
    BuildContext context, {
    required String title,
    required Map<T, String> options,
    required Set<T> selected,
    required void Function(Set<T>) onDone,
  }) async {
    final result = await showModalBottomSheet<Set<T>>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (_) => _MultiSelectSheet<T>(title: title, options: options, initial: selected),
    );
    if (result != null) onDone(result);
  }
}

class _MultiSelectSheet<T> extends StatefulWidget {
  const _MultiSelectSheet({required this.title, required this.options, required this.initial});
  final String title;
  final Map<T, String> options;
  final Set<T> initial;

  @override
  State<_MultiSelectSheet<T>> createState() => _MultiSelectSheetState<T>();
}

class _MultiSelectSheetState<T> extends State<_MultiSelectSheet<T>> {
  late final Set<T> _selected = {...widget.initial};

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * 0.7),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: UiConstants.fieldGap),
            child: Row(children: [
              Expanded(child: Text(widget.title, style: Theme.of(context).textTheme.titleMedium)),
              TextButton(onPressed: () => setState(_selected.clear), child: const Text('None')),
            ]),
          ),
          Flexible(
            child: ListView(shrinkWrap: true, children: [
              for (final e in widget.options.entries)
                CheckboxListTile(
                  value: _selected.contains(e.key),
                  title: Text(e.value),
                  onChanged: (v) => setState(() => v == true ? _selected.add(e.key) : _selected.remove(e.key)),
                ),
            ]),
          ),
          Padding(
            padding: const EdgeInsets.all(UiConstants.fieldGap),
            child: SizedBox(
              width: double.infinity,
              child: FilledButton(onPressed: () => Navigator.pop(context, _selected), child: const Text('Apply')),
            ),
          ),
        ]),
      ),
    );
  }
}

class _PlainList extends ConsumerWidget {
  const _PlainList();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final q = ref.watch(libraryQueryProvider);
    return ref.watch(libraryListProvider).when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (e, _) => ErrorView(message: friendlyError(e), onRetry: () => ref.invalidate(libraryListProvider)),
          data: (items) {
            if (items.isEmpty) {
              return q.activeFilterCount > 0
                  ? EmptyState(
                      icon: Icons.filter_alt_off,
                      title: 'Nothing matches these filters',
                      actionLabel: 'Clear filters',
                      onAction: ref.read(libraryQueryProvider.notifier).clearFilters,
                    )
                  : EmptyState(
                      icon: Icons.library_books_outlined,
                      title: 'Your library is empty',
                      message: 'Transcripts you create appear here.',
                      actionLabel: 'New transcription',
                      onAction: () => context.push(Routes.newTranscription),
                    );
            }
            return _ResponsiveList(
              itemCount: items.length,
              itemBuilder: (i) => TranscriptCard(transcript: items[i]),
            );
          },
        );
  }
}

class _SearchResults extends ConsumerWidget {
  const _SearchResults();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final q = ref.watch(libraryQueryProvider);
    return ref.watch(librarySearchProvider).when(
          // Keep showing old results while the next query runs.
          skipLoadingOnReload: true,
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (e, _) => ErrorView(message: friendlyError(e)),
          data: (results) {
            if (results.isEmpty) {
              return EmptyState(
                icon: Icons.search_off,
                title: 'No results for "${q.text.trim()}"',
                message: 'Try fewer or different words.',
              );
            }
            return _ResponsiveList(
              itemCount: results.length,
              itemBuilder: (i) => _SearchResultCard(result: results[i]),
            );
          },
        );
  }
}

/// Full width on phones; a centred readable column on tablets/landscape.
class _ResponsiveList extends StatelessWidget {
  const _ResponsiveList({required this.itemCount, required this.itemBuilder});
  final int itemCount;
  final Widget Function(int index) itemBuilder;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: LayoutConstants.expandedMinWidth),
        child: ListView.builder(
          padding: const EdgeInsets.fromLTRB(UiConstants.fieldGap, 0, UiConstants.fieldGap, 88),
          itemCount: itemCount,
          itemBuilder: (_, i) => itemBuilder(i),
        ),
      ),
    );
  }
}

class _SearchResultCard extends StatelessWidget {
  const _SearchResultCard({required this.result});
  final SearchResult result;

  @override
  Widget build(BuildContext context) {
    final t = result.transcript;
    return TranscriptCard(
      transcript: t,
      child: result.hits.isEmpty
          ? null
          : Padding(
              padding: const EdgeInsets.only(top: LayoutConstants.gap, right: UiConstants.fieldGap),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                for (final h in result.hits)
                  InkWell(
                    onTap: () => context.push(Routes.transcript(t.id, atMs: h.startMs)),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: LayoutConstants.smallGap),
                      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(formatTimestamp(h.startMs),
                            style: Theme.of(context)
                                .textTheme
                                .labelMedium
                                ?.copyWith(color: Theme.of(context).colorScheme.primary)),
                        const SizedBox(width: LayoutConstants.gap),
                        Expanded(child: HighlightedText(h.highlighted, maxLines: 2)),
                      ]),
                    ),
                  ),
              ]),
            ),
    );
  }
}

/// Renders text where matches are wrapped in `[[` `]]` with the match bolded
/// on a highlight colour.
class HighlightedText extends StatelessWidget {
  const HighlightedText(this.marked, {super.key, this.maxLines});
  final String marked;
  final int? maxLines;

  static List<(String, bool)> parse(String marked) {
    final parts = <(String, bool)>[];
    final re = RegExp(r'\[\[(.*?)\]\]');
    var last = 0;
    for (final m in re.allMatches(marked)) {
      if (m.start > last) parts.add((marked.substring(last, m.start), false));
      parts.add((m.group(1)!, true));
      last = m.end;
    }
    if (last < marked.length) parts.add((marked.substring(last), false));
    return parts;
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final base = Theme.of(context).textTheme.bodyMedium;
    return Text.rich(
      TextSpan(style: base, children: [
        for (final (text, hit) in parse(marked))
          TextSpan(
            text: text,
            style: hit
                ? TextStyle(
                    fontWeight: FontWeight.bold,
                    backgroundColor: scheme.tertiaryContainer,
                    color: scheme.onTertiaryContainer)
                : null,
          ),
      ]),
      maxLines: maxLines,
      overflow: maxLines == null ? null : TextOverflow.ellipsis,
    );
  }
}
