import 'enums.dart';

enum SortOption { newest, oldest, titleAsc, titleDesc, longest, shortest }

enum StatusGroup { done, inProgress, failed }

/// Immutable search + filter + sort state for the Library.
class LibraryQuery {
  const LibraryQuery({
    this.text = '',
    this.folderIds = const {},
    this.includeNoFolder = false,
    this.tags = const {},
    this.types = const {},
    this.statuses = const {},
    this.favoritesOnly = false,
    this.range,
    this.sort = SortOption.newest,
  });

  final String text;
  final Set<String> folderIds;
  final bool includeNoFolder;
  final Set<String> tags;
  final Set<SourceType> types;
  final Set<StatusGroup> statuses;
  final bool favoritesOnly;
  final ({DateTime start, DateTime end})? range;
  final SortOption sort;

  bool get hasText => text.trim().isNotEmpty;

  /// Number of active filters (search text and sort are not counted).
  int get activeFilterCount =>
      ((folderIds.isNotEmpty || includeNoFolder) ? 1 : 0) +
      (tags.isNotEmpty ? 1 : 0) +
      (types.isNotEmpty ? 1 : 0) +
      (statuses.isNotEmpty ? 1 : 0) +
      (favoritesOnly ? 1 : 0) +
      (range != null ? 1 : 0);

  LibraryQuery copyWith({
    String? text,
    Set<String>? folderIds,
    bool? includeNoFolder,
    Set<String>? tags,
    Set<SourceType>? types,
    Set<StatusGroup>? statuses,
    bool? favoritesOnly,
    ({DateTime start, DateTime end})? range,
    bool clearRange = false,
    SortOption? sort,
  }) =>
      LibraryQuery(
        text: text ?? this.text,
        folderIds: folderIds ?? this.folderIds,
        includeNoFolder: includeNoFolder ?? this.includeNoFolder,
        tags: tags ?? this.tags,
        types: types ?? this.types,
        statuses: statuses ?? this.statuses,
        favoritesOnly: favoritesOnly ?? this.favoritesOnly,
        range: clearRange ? null : (range ?? this.range),
        sort: sort ?? this.sort,
      );

  /// Clears every filter but keeps the search text and sort.
  LibraryQuery clearFilters() => LibraryQuery(text: text, sort: sort);
}
