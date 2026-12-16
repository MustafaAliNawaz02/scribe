import 'package:flutter_test/flutter_test.dart';
import 'package:scribe/models/groq_models.dart';

void main() {
  test('parses verbose_json with int and double numbers', () {
    final t = GroqTranscription.fromJson({
      'text': 'hi',
      'language': 'english',
      'duration': 600,
      'segments': [
        {'id': 0, 'start': 0, 'end': 4.2, 'text': ' Hello', 'avg_logprob': -0.2, 'no_speech_prob': 0}
      ],
      'x_groq': {'id': 'req_1'},
    });
    expect(t.duration, 600.0);
    expect(t.segments.single.end, 4.2);
    expect(t.requestId, 'req_1');
  });

  test('tolerates missing segments', () {
    expect(GroqTranscription.fromJson({'text': 'x'}).segments, isEmpty);
  });
}
