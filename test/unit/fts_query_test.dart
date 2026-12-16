import 'package:flutter_test/flutter_test.dart';
import 'package:scribe/models/enums.dart';
import 'package:scribe/models/library_query.dart';
import 'package:scribe/services/local_db/daos/library_dao.dart';
import 'package:scribe/utils/fts_query.dart';

void main() {
  test('tokens become quoted prefix matches', () {
    expect(buildFtsQuery('eigen value'), '"eigen"* "value"*');
  });

  test('quotes are stripped and empty input is null', () {
    expect(buildFtsQuery('say "hi"'), '"say"* "hi"*');
    expect(buildFtsQuery('   '), isNull);
  });

  test('activeFilterCount ignores text and sort', () {
    const q = LibraryQuery(text: 'x', sort: SortOption.oldest);
    expect(q.activeFilterCount, 0);
    final f = q.copyWith(favoritesOnly: true, types: {SourceType.videoFile}, tags: {'a'});
    expect(f.activeFilterCount, 3);
    expect(f.clearFilters().activeFilterCount, 0);
    expect(f.clearFilters().text, 'x');
  });

  test('filter SQL combines clauses with matching args', () {
    final q = const LibraryQuery().copyWith(
        folderIds: {'f1'}, includeNoFolder: true, tags: {'a', 'b'}, favoritesOnly: true);
    final f = LibraryDao.buildFilters(q);
    expect(f.clauses.length, 3);
    expect(f.args.length, 3); // f1, a, b
    expect(f.clauses.first, contains('folder_id IS NULL'));
  });
}
