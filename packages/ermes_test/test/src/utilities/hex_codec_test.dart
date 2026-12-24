import 'dart:typed_data';

import 'package:iermes/iermes.dart';
import 'package:test/test.dart';

void main() {
  group('hex_codec', () {
    group('bytesToHex', () {
      test('encodes lowercase, zero-padded hex', () {
        expect(bytesToHex([0, 1, 15, 16, 255]), equals('00010f10ff'));
      });

      test('encodes an empty list as an empty string', () {
        expect(bytesToHex(<int>[]), isEmpty);
      });

      test('joins bytes with the given separator', () {
        expect(bytesToHex([1, 171], separator: ' '), equals('01 ab'));
      });
    });

    group('hexToBytes', () {
      test('round-trips with bytesToHex', () {
        final bytes = Uint8List.fromList([0, 7, 128, 254, 255]);
        expect(hexToBytes(bytesToHex(bytes)), equals(bytes));
      });

      test('accepts upper and lower case', () {
        expect(hexToBytes('AbCd'), equals(Uint8List.fromList([0xab, 0xcd])));
      });

      test('decodes an empty string to no bytes', () {
        expect(hexToBytes(''), isEmpty);
      });

      test('throws ErmesValidationException on odd length', () {
        expect(
          () => hexToBytes('abc'),
          throwsA(isA<ErmesValidationException>()),
        );
      });

      test('throws ErmesValidationException on non-hex characters', () {
        expect(
          () => hexToBytes('zz'),
          throwsA(isA<ErmesValidationException>()),
        );
      });

      test('rejects a 0x prefix (it must be stripped with cleanHex first)', () {
        expect(
          () => hexToBytes('0xab'),
          throwsA(isA<ErmesValidationException>()),
        );
      });
    });

    group('cleanHex', () {
      test('strips whitespace and 0x prefix, lower-cases, pads to even', () {
        expect(cleanHex('  0XA B c '), equals('0abc'));
        expect(cleanHex('ab c d'), equals('abcd'));
      });

      test('output decodes with hexToBytes', () {
        expect(
          hexToBytes(cleanHex('0x1 2 3')),
          equals(Uint8List.fromList([0x01, 0x23])),
        );
      });
    });
  });
}
