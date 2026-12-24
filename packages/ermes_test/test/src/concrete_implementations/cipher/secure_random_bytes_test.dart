import 'package:ermes_cipher/ermes_cipher.dart';
import 'package:iermes/iermes.dart';
import 'package:test/test.dart';

void main() => testSecureRandomBytes();

/// Tests the OS-seeded random byte helper and the AES key hex generator
/// built on top of it.
void testSecureRandomBytes() {
  group('secureRandomBytes', () {
    test('returns exactly the requested number of bytes', () {
      expect(secureRandomBytes(32), hasLength(32));
      expect(secureRandomBytes(0), isEmpty);
    });

    test('back-to-back calls produce distinct values', () {
      final values = {
        for (var i = 0; i < 200; i++) secureRandomBytes(32).join(','),
      };
      expect(values, hasLength(200));
    });

    test('throws ErmesValidationException on a negative length', () {
      expect(
        () => secureRandomBytes(-1),
        throwsA(isA<ErmesValidationException>()),
      );
    });
  });

  group('generateAesKeyHex', () {
    test('returns 64 lowercase hex characters (256 bits)', () {
      final key = generateAesKeyHex();
      expect(key, matches(RegExp(r'^[0-9a-f]{64}$')));
    });

    test('is accepted back by hexToBytes as a 32-byte key', () {
      expect(hexToBytes(generateAesKeyHex()), hasLength(32));
    });

    test('back-to-back keys are distinct', () {
      final keys = {for (var i = 0; i < 100; i++) generateAesKeyHex()};
      expect(keys, hasLength(100));
    });
  });
}
