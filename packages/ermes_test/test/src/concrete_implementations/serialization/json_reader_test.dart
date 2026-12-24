import 'package:iermes/iermes.dart';
import 'package:iermes/src/types/common/json_reader.dart';
import 'package:test/test.dart';

void main() {
  group('JsonReader', () {
    final json = <String, dynamic>{
      's': 'text',
      'n': 7.9,
      'm': <String, dynamic>{'k': 1},
      'd': '2026-01-02T03:04:05.000Z',
      'bad': 5,
    };

    test('string returns a present string', () {
      expect(JsonReader.string(json, 's'), 'text');
    });

    test('string throws ErmesSerializationException on absent or mistyped',
        () {
      expect(
        () => JsonReader.string(json, 'missing'),
        throwsA(isA<ErmesSerializationException>()),
      );
      expect(
        () => JsonReader.string(json, 'bad'),
        throwsA(isA<ErmesSerializationException>()),
      );
    });

    test('optionalString returns null when absent and throws when mistyped',
        () {
      expect(JsonReader.optionalString(json, 'missing'), isNull);
      expect(
        () => JsonReader.optionalString(json, 'bad'),
        throwsA(isA<ErmesSerializationException>()),
      );
    });

    test('integer truncates a number and throws on a string', () {
      expect(JsonReader.integer(json, 'n'), 7);
      expect(
        () => JsonReader.integer(json, 's'),
        throwsA(isA<ErmesSerializationException>()),
      );
    });

    test('optionalInteger returns null when absent', () {
      expect(JsonReader.optionalInteger(json, 'missing'), isNull);
      expect(
        () => JsonReader.optionalInteger(json, 's'),
        throwsA(isA<ErmesSerializationException>()),
      );
    });

    test('map returns an object and throws on a non-object', () {
      expect(JsonReader.map(json, 'm'), {'k': 1});
      expect(
        () => JsonReader.map(json, 's'),
        throwsA(isA<ErmesSerializationException>()),
      );
    });

    test('dateTime parses ISO-8601 and throws on an invalid date', () {
      expect(
        JsonReader.dateTime(json, 'd'),
        DateTime.utc(2026, 1, 2, 3, 4, 5),
      );
      expect(
        () => JsonReader.dateTime(json, 's'),
        throwsA(isA<ErmesSerializationException>()),
      );
    });

    test('optionalDateTime returns null when absent and throws when invalid',
        () {
      expect(JsonReader.optionalDateTime(json, 'missing'), isNull);
      expect(
        () => JsonReader.optionalDateTime(json, 'bad'),
        throwsA(isA<ErmesSerializationException>()),
      );
    });
  });
}
