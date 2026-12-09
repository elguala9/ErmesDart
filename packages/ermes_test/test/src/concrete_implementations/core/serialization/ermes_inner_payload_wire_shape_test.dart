import 'dart:convert';
import 'dart:typed_data';

import 'package:ermes_core/ermes_core.dart';
import 'package:iermes/iermes.dart';
import 'package:test/test.dart';

Map<String, Object?> _wireInner(MessageType element) {
  final root = buildMessageRoot(element, 'wire-shape-peer');
  final json = root.messageJson;
  if (json == null) {
    throw StateError('expected a plaintext root');
  }
  // Round-trip through text, as the peer sees it.
  final decoded = jsonDecode(jsonEncode(json));
  if (decoded is! Map<String, Object?>) {
    throw StateError('not an object');
  }
  return decoded;
}

/// RFC section 7.2: the inner payload is a single `{type, message}` object.
void testErmesInnerPayloadWireShape() {
  group('Inner payload wire shape (RFC 7.2)', () {
    test('data message is exactly {type: data, message: {id, data}}', () {
      final data = Uint8List.fromList([1, 2, 3]);
      final inner =
          _wireInner(MessageType.data(MessageData(id: 5, data: data)));
      expect(inner.keys.toSet(), equals({'type', 'message'}));
      expect(inner['type'], equals('data'));
      final message = inner['message'];
      expect(message, isA<Map<String, Object?>>());
      expect(message, containsPair('id', 5));
      expect(message, isNot(contains('type')));
    });

    test('service message is exactly {type: service, message: {...}}', () {
      final inner = _wireInner(const MessageType.service(
          ServiceMessageArrayRequest(id: 7, arrayId: [1, 2])));
      expect(inner.keys.toSet(), equals({'type', 'message'}));
      expect(inner['type'], equals('service'));
      expect(inner['message'], containsPair('id', 7));
    });

    test('no outer base wrapper is emitted', () {
      final data = Uint8List.fromList([4]);
      final inner =
          _wireInner(MessageType.data(MessageData(id: 1, data: data)));
      expect(inner['type'], isNot(equals('base')));
    });

    test('InternalMessage decodes the single-object shape', () {
      final element = MessageType.data(
          MessageData(id: 9, data: Uint8List.fromList([7])));
      final decoded = InternalMessage.fromJson(element.toJson());
      expect(decoded.message.toJson(), equals(element.toJson()));
      expect(decoded.type, equals(MessageValue.base));
    });

    test('InternalMessage rejects the old wrapped shape', () {
      final element = MessageType.data(
          MessageData(id: 9, data: Uint8List.fromList([7])));
      final old = {'message': element.toJson(), 'type': 'base'};
      expect(() => InternalMessage.fromJson(old), throwsA(anything));
    });
  });
}

void main() {
  testErmesInnerPayloadWireShape();
}
