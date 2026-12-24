import 'dart:typed_data';

import 'package:ermes_signaling/ermes_signaling.dart';
import 'package:test/test.dart';

/// Binding Success Response for 192.0.2.1:3478 with a single
/// XOR-MAPPED-ADDRESS attribute (port and address XORed per RFC 5389).
Uint8List _successResponse({int messageType = 0x0101}) => Uint8List.fromList([
  messageType >> 8, messageType & 0xFF, // message type
  0x00, 0x0C, // message length (one 12-byte attribute)
  0x21, 0x12, 0xA4, 0x42, // magic cookie
  ...List<int>.filled(12, 0x7E), // transaction id
  0x00, 0x20, 0x00, 0x08, // XOR-MAPPED-ADDRESS, length 8
  0x00, 0x01, // reserved, family IPv4
  0x2C, 0x84, // 3478 ^ 0x2112
  0xE1, 0x12, 0xA6, 0x43, // 192.0.2.1 ^ 0x2112A442
]);

void testStunBindingWire() {
  group('buildStunBindingRequest', () {
    test('produces a 20-byte Binding Request with the magic cookie', () {
      final req = buildStunBindingRequest();
      expect(req.length, equals(stunHeaderLength));
      expect(req[0], equals(0x00));
      expect(req[1], equals(0x01));
      expect(req[2], equals(0x00));
      expect(req[3], equals(0x00));
      expect(req.sublist(4, 8), equals([0x21, 0x12, 0xA4, 0x42]));
    });

    test('uses a fresh random transaction id on each call', () {
      final a = buildStunBindingRequest();
      final b = buildStunBindingRequest();
      expect(a.sublist(8), isNot(equals(b.sublist(8))));
    });
  });

  group('parseXorMappedAddress', () {
    test('decodes a canned Binding Success Response', () {
      final parsed = parseXorMappedAddress(_successResponse());
      expect(parsed, isNotNull);
      expect(parsed!.ip, equals('192.0.2.1'));
      expect(parsed.port, equals(3478));
    });

    test('returns null for a Binding Request (not a success response)', () {
      expect(
        parseXorMappedAddress(_successResponse(messageType: 0x0001)),
        isNull,
      );
    });

    test('returns null for data shorter than the STUN header', () {
      expect(parseXorMappedAddress(Uint8List(10)), isNull);
    });

    test('returns null when no XOR-MAPPED-ADDRESS attribute is present', () {
      final data = Uint8List.fromList([
        0x01,
        0x01,
        0x00,
        0x00,
        0x21,
        0x12,
        0xA4,
        0x42,
        ...List<int>.filled(12, 0x00),
      ]);
      expect(parseXorMappedAddress(data), isNull);
    });

    test('skips a padded attribute before the XOR-MAPPED-ADDRESS', () {
      final data = Uint8List.fromList([
        0x01, 0x01, 0x00, 0x10,
        0x21, 0x12, 0xA4, 0x42,
        ...List<int>.filled(12, 0x7E),
        0x80, 0x22, 0x00, 0x03, // SOFTWARE, 3 bytes + 1 byte padding
        0x61, 0x62, 0x63, 0x00,
        0x00, 0x20, 0x00, 0x08,
        0x00, 0x01, 0x2C, 0x84,
        0xE1, 0x12, 0xA6, 0x43,
      ]);
      final parsed = parseXorMappedAddress(data);
      expect(parsed?.ip, equals('192.0.2.1'));
      expect(parsed?.port, equals(3478));
    });

    test('returns null for a truncated XOR-MAPPED-ADDRESS value', () {
      final full = _successResponse();
      final truncated = Uint8List.sublistView(full, 0, full.length - 4);
      expect(parseXorMappedAddress(truncated), isNull);
    });
  });
}

void main() {
  testStunBindingWire();
}
