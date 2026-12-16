import 'package:flutter_test/flutter_test.dart';
import 'package:scribe/models/groq_models.dart';
import 'package:scribe/utils/hallucination_filter.dart';

GroqSegment seg(String text, {double lp = -0.2, double ns = 0.01}) =>
    GroqSegment(id: 0, start: 0, end: 1, text: text, avgLogprob: lp, noSpeechProb: ns);

void main() {
  test('drops silent hallucinations', () {
    final out = filterHallucinations([
      seg('Hello'),
      seg('Thank you.', lp: -1.5, ns: 0.95),
    ]);
    expect(out.map((s) => s.text), ['Hello']);
  });

  test('keeps low-confidence speech that is not silence', () {
    expect(filterHallucinations([seg('mumble', lp: -1.5, ns: 0.1)]), hasLength(1));
  });

  test('collapses runs longer than 3', () {
    final out = filterHallucinations([for (var i = 0; i < 5; i++) seg('Yes.')]);
    expect(out, hasLength(1));
  });

  test('keeps runs of 3 or fewer', () {
    expect(filterHallucinations([for (var i = 0; i < 3; i++) seg('Yes.')]), hasLength(3));
  });
}
