import 'package:flutter_test/flutter_test.dart';
import 'package:organizer/utils/id_format.dart';

void main() {
  group('toAlphaCode', () {
    test('encodes numbers as base 36', () {
      expect(toAlphaCode(1), '1');
      expect(toAlphaCode(9), '9');
      expect(toAlphaCode(10), 'A');
      expect(toAlphaCode(35), 'Z');
      expect(toAlphaCode(36), '10');
      expect(toAlphaCode(100), '2S');
    });

    test('returns 0 for zero and negative numbers', () {
      expect(toAlphaCode(0), '0');
      expect(toAlphaCode(-5), '0');
    });
  });

  group('fromAlphaCode', () {
    test('is the inverse of toAlphaCode', () {
      for (final n in [1, 9, 10, 35, 36, 100, 1295, 1296, 46655, 987654]) {
        expect(fromAlphaCode(toAlphaCode(n)), n, reason: 'n=$n');
      }
    });

    test('ignores case', () {
      expect(fromAlphaCode('2s'), 100);
      expect(fromAlphaCode('2S'), 100);
    });

    test('rejects empty, zero and non-alphanumeric input', () {
      expect(fromAlphaCode(''), isNull);
      expect(fromAlphaCode('0'), isNull);
      expect(fromAlphaCode('A-1'), isNull);
      expect(fromAlphaCode('Kiste 3'), isNull);
      expect(fromAlphaCode('ÄB'), isNull);
    });

    test('reads ordinary words as codes, so callers must not treat every '
        'parse as a code match', () {
      expect(fromAlphaCode('Akku'), isNotNull);
    });
  });

  group('containerAlphaCode', () {
    test('converts numeric container numbers', () {
      expect(containerAlphaCode('36'), '10');
    });

    test('keeps manual codes and upper-cases them', () {
      expect(containerAlphaCode('k-12'), 'K-12');
    });
  });
}
