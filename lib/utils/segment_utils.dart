import '../models/segment.dart';

/// Index of the segment playing at [ms] (last segment starting at or before
/// it), or -1 before the first. [segments] must be sorted by start time.
int segmentIndexAt(List<Segment> segments, int ms) {
  var lo = 0, hi = segments.length - 1, ans = -1;
  while (lo <= hi) {
    final mid = (lo + hi) >> 1;
    if (segments[mid].startMs <= ms) {
      ans = mid;
      lo = mid + 1;
    } else {
      hi = mid - 1;
    }
  }
  return ans;
}
