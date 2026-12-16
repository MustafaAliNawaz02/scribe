import '../models/groq_models.dart';
import 'constants.dart';

/// Removes text Whisper invents over silence.
///
/// 1. Drops segments that are very likely silence (high no-speech probability
///    combined with a low average log-probability).
/// 2. Collapses runs of more than [FilterConstants.maxIdenticalRun] identical
///    consecutive texts into a single segment.
List<GroqSegment> filterHallucinations(List<GroqSegment> segments) {
  final kept = segments.where((s) => !_isLikelySilence(s)).toList();
  final result = <GroqSegment>[];
  var i = 0;
  while (i < kept.length) {
    var j = i;
    final key = kept[i].text.trim().toLowerCase();
    while (j + 1 < kept.length && kept[j + 1].text.trim().toLowerCase() == key) {
      j++;
    }
    final runLength = j - i + 1;
    if (runLength > FilterConstants.maxIdenticalRun) {
      result.add(kept[i]);
    } else {
      result.addAll(kept.sublist(i, j + 1));
    }
    i = j + 1;
  }
  return result;
}

bool _isLikelySilence(GroqSegment s) =>
    s.noSpeechProb > FilterConstants.noSpeechThreshold &&
    s.avgLogprob < FilterConstants.lowLogProbThreshold;
