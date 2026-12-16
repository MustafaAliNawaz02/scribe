import 'package:flutter_test/flutter_test.dart';
import 'package:scribe/utils/validators.dart';

void main() {
  group('email', () {
    test('accepts valid', () => expect(Validators.email(' a@b.co '), isNull));
    test('rejects invalid', () {
      expect(Validators.email(''), isNotNull);
      expect(Validators.email('a@b'), isNotNull);
      expect(Validators.email('a b@c.com'), isNotNull);
    });
  });

  group('password', () {
    test('needs 8+ with letter and digit', () {
      expect(Validators.password('abc12345'), isNull);
      expect(Validators.password('abc1'), isNotNull);
      expect(Validators.password('abcdefgh'), isNotNull);
      expect(Validators.password('12345678'), isNotNull);
    });
    test('max 64', () => expect(Validators.password('a1' * 33), isNotNull));
    test('confirm must match', () {
      expect(Validators.confirmPassword('x', 'x'), isNull);
      expect(Validators.confirmPassword('x', 'y'), isNotNull);
    });
  });

  group('name', () {
    test('accepts unicode letters', () {
      expect(Validators.name("Anne-Marie O'Neil"), isNull);
      expect(Validators.name('قاسم'), isNull);
    });
    test('rejects short/digits', () {
      expect(Validators.name('A'), isNotNull);
      expect(Validators.name('Bob3'), isNotNull);
    });
  });

  test('title length', () {
    expect(Validators.title('  '), isNotNull);
    expect(Validators.title('x' * 121), isNotNull);
    expect(Validators.title('ok'), isNull);
  });

  test('groq key', () {
    expect(Validators.groqKey('gsk_${'a' * 20}'), isNull);
    expect(Validators.groqKey('abc'), isNotNull);
  });
}
