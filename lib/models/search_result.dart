import 'transcript.dart';

class SearchHit {
  const SearchHit({required this.segmentId, required this.startMs, required this.highlighted});
  final int segmentId;
  final int startMs;

  /// Text with matches wrapped in `[[` and `]]`.
  final String highlighted;
}

/// One transcript in search mode with up to 3 matching lines.
class SearchResult {
  const SearchResult({required this.transcript, required this.titleMatch, required this.hits});
  final Transcript transcript;
  final bool titleMatch;
  final List<SearchHit> hits;
}
