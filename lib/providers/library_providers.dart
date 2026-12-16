import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/library_query.dart';
import '../models/search_result.dart';
import '../models/transcript.dart';
import 'db_providers.dart';

class LibraryQueryNotifier extends Notifier<LibraryQuery> {
  @override
  LibraryQuery build() => const LibraryQuery();

  void set(LibraryQuery q) => state = q;
  void setText(String text) => state = state.copyWith(text: text);
  void clearFilters() => state = state.clearFilters();
}

final libraryQueryProvider =
    NotifierProvider<LibraryQueryNotifier, LibraryQuery>(LibraryQueryNotifier.new);

/// Plain list when there is no search text.
final libraryListProvider = StreamProvider<List<Transcript>>((ref) {
  final q = ref.watch(libraryQueryProvider);
  return ref.watch(libraryDaoProvider).watch(q);
});

/// Grouped results when the search box is non-empty.
final librarySearchProvider = StreamProvider<List<SearchResult>>((ref) {
  final q = ref.watch(libraryQueryProvider);
  return ref.watch(libraryDaoProvider).watchSearch(q);
});

final allTagsProvider = StreamProvider<List<String>>((ref) => ref.watch(libraryDaoProvider).watchAllTags());
