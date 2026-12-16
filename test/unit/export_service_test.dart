import 'package:flutter_test/flutter_test.dart';
import 'package:scribe/models/segment.dart';
import 'package:scribe/models/transcript.dart';
import 'package:scribe/services/export_service.dart';

Transcript _t() => const Transcript(
      id: 't1',
      title: 'Lecture 1',
      sourceType: SourceType.audioFile,
      originalFileName: 'a.mp3',
      fileSizeBytes: 1,
      status: TranscriptStatus.done,
      durationMs: 65000,
      createdAt: 0,
      updatedAt: 0,
    );

Segment _s(int start, int end, String text) => Segment(
    transcriptId: 't1', idx: 0, chunkIndex: 0, startMs: start, endMs: end, text: text);

void main() {
  test('SRT uses comma milliseconds and numbered cues', () {
    final srt = ExportService.buildSrt([_s(0, 4200, 'Hello there')]);
    expect(srt, startsWith('1\n00:00:00,000 --> 00:00:04,200\nHello there'));
  });

  test('VTT has header and dot milliseconds', () {
    final vtt = ExportService.buildVtt([_s(1000, 2500, 'Hi')]);
    expect(vtt, startsWith('WEBVTT'));
    expect(vtt, contains('00:00:01.000 --> 00:00:02.500'));
  });

  test('long segment is split into cues of max 2 lines x 42 chars', () {
    final text = List.filled(40, 'word').join(' ');
    final cues = ExportService.splitIntoCues(_s(0, 10000, text));
    expect(cues.length, greaterThan(1));
    for (final c in cues) {
      final lines = c.text.split('\n');
      expect(lines.length, lessThanOrEqualTo(2));
      for (final l in lines) {
        expect(l.length, lessThanOrEqualTo(42));
      }
    }
    expect(cues.first.start, 0);
    expect(cues.last.end, 10000);
  });

  test('TXT includes timestamps only when asked', () {
    final segs = [_s(61000, 62000, 'Later')];
    expect(ExportService.buildTxt(_t(), segs), contains('[00:01:01] Later'));
    expect(ExportService.buildTxt(_t(), segs, timestamps: false), isNot(contains('[00:01:01]')));
  });

  test('Send to AI stays one part when short', () {
    final parts = ExportService.buildSendToAi(
        t: _t(), segments: [_s(0, 1, 'Hi')], presetBody: 'Summarise', timestamps: true, maxChars: 100000);
    expect(parts, hasLength(1));
    expect(parts.single, contains('Summarise'));
  });

  test('Send to AI splits long text; last part carries the preset', () {
    final segs = [for (var i = 0; i < 400; i++) _s(i * 1000, i * 1000 + 900, 'sentence number $i with padding words')];
    final parts = ExportService.buildSendToAi(
        t: _t(), segments: segs, presetBody: 'PRESET', timestamps: false, maxChars: 5000);
    expect(parts.length, greaterThan(1));
    expect(parts.first, contains("Reply only 'OK'"));
    expect(parts.first, isNot(contains('PRESET')));
    expect(parts.last, contains('PRESET'));
  });

  test('file names are sanitised', () {
    expect(ExportService.sanitizeFileName('a/b:c?'), 'a_b_c_');
    expect(ExportService.sanitizeFileName('   '), 'transcript');
  });
}
