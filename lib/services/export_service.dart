import 'dart:io';

import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:share_plus/share_plus.dart';

import '../models/segment.dart';
import '../models/transcript.dart';
import '../utils/constants.dart';
import '../utils/formatters.dart';
import '../utils/logger.dart';

enum ExportFormat { txt, md, srt, vtt, pdf }

/// Pure text builders (unit-testable) plus file/share helpers.
class ExportService {
  static const _tag = 'ExportService';

  // ------------------------------------------------------------ text builders

  static String _clock(int ms) {
    final d = Duration(milliseconds: ms);
    String two(int n) => n.toString().padLeft(2, '0');
    return '${two(d.inHours)}:${two(d.inMinutes % 60)}:${two(d.inSeconds % 60)}';
  }

  static String _header(Transcript t) {
    final date = DateFormat('d MMM yyyy').format(DateTime.fromMillisecondsSinceEpoch(t.createdAt));
    return '${t.title}\n$date · ${formatDuration(t.durationMs)}';
  }

  static String buildTxt(Transcript t, List<Segment> segments, {bool timestamps = true}) {
    final lines = segments.map((s) => timestamps ? '[${_clock(s.startMs)}] ${s.text}' : s.text);
    return '${_header(t)}\n\n${lines.join('\n')}\n';
  }

  static String buildMarkdown(Transcript t, List<Segment> segments, {bool timestamps = true}) {
    final b = StringBuffer('# ${t.title}\n\n')
      ..writeln('- Date: ${DateFormat('d MMM yyyy').format(DateTime.fromMillisecondsSinceEpoch(t.createdAt))}')
      ..writeln('- Duration: ${formatDuration(t.durationMs)}')
      ..writeln('- Words: ${t.wordCount}')
      ..writeln('\n## Transcript\n');
    for (final s in segments) {
      b.writeln(timestamps ? '**[${_clock(s.startMs)}]** ${s.text}\n' : '${s.text}\n');
    }
    return b.toString();
  }

  static String _cueTime(int ms, String sep) {
    final d = Duration(milliseconds: ms);
    String two(int n) => n.toString().padLeft(2, '0');
    final millis = (ms % 1000).toString().padLeft(3, '0');
    return '${two(d.inHours)}:${two(d.inMinutes % 60)}:${two(d.inSeconds % 60)}$sep$millis';
  }

  /// Splits a segment into cues of at most 2 lines x 42 chars, dividing the
  /// time in proportion to word count.
  static List<({int start, int end, String text})> splitIntoCues(Segment s) {
    final words = s.text.trim().split(RegExp(r'\s+')).where((w) => w.isNotEmpty).toList();
    if (words.isEmpty) return const [];
    final cueTexts = <List<String>>[]; // each cue = list of lines
    var lines = <String>[];
    var line = '';
    void pushLine() {
      if (line.isNotEmpty) lines.add(line);
      line = '';
    }

    for (final w in words) {
      final candidate = line.isEmpty ? w : '$line $w';
      if (candidate.length > ExportConstants.srtLineWidth && line.isNotEmpty) {
        pushLine();
        if (lines.length == ExportConstants.srtMaxLines) {
          cueTexts.add(lines);
          lines = <String>[];
        }
        line = w;
      } else {
        line = candidate;
      }
    }
    pushLine();
    if (lines.isNotEmpty) cueTexts.add(lines);

    final wordCounts = [for (final c in cueTexts) c.join(' ').split(' ').length];
    final totalWords = wordCounts.fold<int>(0, (a, b) => a + b);
    final duration = (s.endMs - s.startMs).clamp(0, 1 << 31);
    final cues = <({int start, int end, String text})>[];
    var elapsedWords = 0;
    for (var i = 0; i < cueTexts.length; i++) {
      final start = s.startMs + (duration * elapsedWords / totalWords).round();
      elapsedWords += wordCounts[i];
      final end = s.startMs + (duration * elapsedWords / totalWords).round();
      cues.add((start: start, end: end, text: cueTexts[i].join('\n')));
    }
    return cues;
  }

  static String buildSrt(List<Segment> segments) => _cues(segments, ',', false);

  static String buildVtt(List<Segment> segments) => _cues(segments, '.', true);

  static String _cues(List<Segment> segments, String sep, bool vtt) {
    final b = StringBuffer(vtt ? 'WEBVTT\n\n' : '');
    var n = 1;
    for (final s in segments) {
      for (final cue in splitIntoCues(s)) {
        if (!vtt) b.writeln(n);
        b.writeln('${_cueTime(cue.start, sep)} --> ${_cueTime(cue.end, sep)}');
        b.writeln(cue.text);
        b.writeln();
        n++;
      }
    }
    return b.toString();
  }

  // -------------------------------------------------------------- send to AI

  /// Builds the prompt text, split on segment boundaries when longer than
  /// [maxChars]. Parts 1..N-1 ask the AI to wait; the last carries the preset.
  static List<String> buildSendToAi({
    required Transcript t,
    required List<Segment> segments,
    required String presetBody,
    required bool timestamps,
    required int maxChars,
  }) {
    final lines = [
      for (final s in segments) timestamps ? '[${_clock(s.startMs)}] ${s.text}' : s.text,
    ];
    final intro = 'Transcript of "${t.title}" (${formatDuration(t.durationMs)}):\n\n';
    final full = '$presetBody\n\n---\n$intro${lines.join('\n')}';
    final limit = maxChars < ExportConstants.minSendMaxChars ? ExportConstants.minSendMaxChars : maxChars;
    if (full.length <= limit) return [full];

    // Reserve room for the wrapper text, then pack whole lines into parts.
    final reserve = presetBody.length + 200;
    final budget = (limit - reserve).clamp(1000, limit);
    final bodies = <String>[];
    var current = StringBuffer();
    for (final line in lines) {
      if (current.length + line.length + 1 > budget && current.isNotEmpty) {
        bodies.add(current.toString());
        current = StringBuffer();
      }
      current.writeln(line);
    }
    if (current.isNotEmpty) bodies.add(current.toString());

    final n = bodies.length;
    return [
      for (var i = 0; i < n; i++)
        i < n - 1
            ? "Part ${i + 1}/$n of a transcript. Reply only 'OK' until you receive the final part.\n\n${bodies[i]}"
            : 'Part $n/$n (final part). $presetBody\n\n---\n$intro${bodies[i]}',
    ];
  }

  static int estimateWords(List<Segment> segments) => segments.fold<int>(
      0, (a, s) => a + s.text.trim().split(RegExp(r'\s+')).where((w) => w.isNotEmpty).length);

  // ------------------------------------------------------------ file + share

  static String sanitizeFileName(String title) {
    final cleaned = title.replaceAll(RegExp(r'[\\/:*?"<>|\x00-\x1F]'), '_').trim();
    return cleaned.isEmpty ? 'transcript' : cleaned;
  }

  Future<File> writeExport(Transcript t, List<Segment> segments, ExportFormat format,
      {bool timestamps = true}) async {
    final dir = await getTemporaryDirectory();
    final file = File(p.join(dir.path, '${sanitizeFileName(t.title)}.${format.name}'));
    switch (format) {
      case ExportFormat.txt:
        await file.writeAsString(buildTxt(t, segments, timestamps: timestamps));
      case ExportFormat.md:
        await file.writeAsString(buildMarkdown(t, segments, timestamps: timestamps));
      case ExportFormat.srt:
        await file.writeAsString(buildSrt(segments));
      case ExportFormat.vtt:
        await file.writeAsString(buildVtt(segments));
      case ExportFormat.pdf:
        await file.writeAsBytes(await _buildPdf(t, segments, timestamps));
    }
    return file;
  }

  Future<void> shareFile(File file) =>
      SharePlus.instance.share(ShareParams(files: [XFile(file.path)]));

  Future<void> shareText(String text) => SharePlus.instance.share(ShareParams(text: text));

  Future<List<int>> _buildPdf(Transcript t, List<Segment> segments, bool timestamps) async {
    final base = await _loadFont(ExportConstants.fontSansAsset);
    final arabic = await _loadFont(ExportConstants.fontArabicAsset);
    final theme = base == null
        ? pw.ThemeData()
        : pw.ThemeData.withFont(base: base, fontFallback: [if (arabic != null) arabic]);
    final doc = pw.Document();
    doc.addPage(pw.MultiPage(
      pageFormat: PdfPageFormat.a4,
      theme: theme,
      build: (context) => [
        pw.Header(level: 0, text: t.title),
        pw.Text(_header(t).split('\n').last),
        pw.SizedBox(height: 12),
        for (final s in segments)
          pw.Padding(
            padding: const pw.EdgeInsets.only(bottom: 6),
            child: pw.Text(timestamps ? '[${_clock(s.startMs)}] ${s.text}' : s.text,
                textDirection: _isRtl(s.text) ? pw.TextDirection.rtl : pw.TextDirection.ltr),
          ),
      ],
    ));
    return doc.save();
  }

  static bool _isRtl(String text) => RegExp(r'[؀-ۿ]').hasMatch(text);

  Future<pw.Font?> _loadFont(String asset) async {
    try {
      return pw.Font.ttf(await rootBundle.load(asset));
    } catch (_) {
      Log.d(_tag, 'Font asset $asset not bundled; using default');
      return null;
    }
  }
}
