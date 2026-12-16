import 'package:flutter_test/flutter_test.dart';
import 'package:scribe/models/segment.dart';
import 'package:scribe/screens/library/library_screen.dart';
import 'package:scribe/services/repositories/profile_repository.dart';
import 'package:scribe/utils/segment_utils.dart';
import 'package:scribe/utils/validators.dart';
import 'package:scribe/widgets/transcript_actions.dart';

Segment _seg(int start) => Segment(
    transcriptId: 't', idx: start, chunkIndex: 0, startMs: start, endMs: start + 1000, text: 'x');

void main() {
  group('segmentIndexAt', () {
    final segs = [_seg(0), _seg(2000), _seg(5000)];

    test('finds the segment containing a position', () {
      expect(segmentIndexAt(segs, 0), 0);
      expect(segmentIndexAt(segs, 1999), 0);
      expect(segmentIndexAt(segs, 2000), 1);
      expect(segmentIndexAt(segs, 99999), 2);
    });

    test('returns -1 before the first segment or when empty', () {
      expect(segmentIndexAt([_seg(500)], 100), -1);
      expect(segmentIndexAt(const [], 100), -1);
    });
  });

  group('HighlightedText.parse', () {
    test('splits [[marked]] matches', () {
      expect(HighlightedText.parse('a [[b]] c [[d]]'), [('a ', false), ('b', true), (' c ', false), ('d', true)]);
    });

    test('plain text is one unmarked part', () {
      expect(HighlightedText.parse('hello'), [('hello', false)]);
    });
  });

  group('tags', () {
    test('parseTags trims and drops blanks', () {
      expect(parseTags(' math , ,physics,'), ['math', 'physics']);
    });

    test('Validators.tags limits count, charset and duplicates', () {
      expect(Validators.tags(['ok', 'also-ok_1', 'اردو']), isNull);
      expect(Validators.tags(List.generate(11, (i) => 't$i')), isNotNull);
      expect(Validators.tags(['bad!']), isNotNull);
      expect(Validators.tags(['A', 'a']), isNotNull);
    });
  });

  group('ProfileRepository.storagePathFromUrl', () {
    test('extracts our bucket path', () {
      expect(
        ProfileRepository.storagePathFromUrl(
            'https://x.supabase.co/storage/v1/object/public/attachments/uid/profile/avatar_1.jpg'),
        'uid/profile/avatar_1.jpg',
      );
    });

    test('ignores other URLs', () {
      expect(ProfileRepository.storagePathFromUrl('https://lh3.googleusercontent.com/a/abc'), isNull);
      expect(ProfileRepository.storagePathFromUrl(null), isNull);
    });
  });
}
