import 'package:iermes/iermes.dart';
import 'package:test/test.dart';
import '../helpers/typed_as.dart';

void main() {
  group('ServiceMessage - Acknowledge Fields', () {
    test('Create ServiceMessageAcknowledge with acknowledge fields', () {
      const msg = ServiceMessageAcknowledge(
        id: 1,
        ackCurrentId: 10,
        ackLastReceivedId: 5,
      );

      expect(msg.id, equals(1));
      expect(msg.ackCurrentId, equals(10));
      expect(msg.ackLastReceivedId, equals(5));
    });

    test('JSON serialization - toJson includes acknowledge fields', () {
      const msg = ServiceMessageAcknowledge(
        id: 1,
        ackCurrentId: 10,
        ackLastReceivedId: 5,
      );

      final json = msg.toJson();

      expect(json['id'], equals(1));
      expect(json['reason'], equals('a'));
      expect(json['ackCurrentId'], equals(10));
      expect(json['ackLastReceivedId'], equals(5));
    });

    test('JSON deserialization - fromJson parses acknowledge fields', () {
      final json = {
        'id': 1,
        'reason': 'a',
        'ackCurrentId': 10,
        'ackLastReceivedId': 5,
      };

      final msg = ServiceMessage.fromJson(json);

      expect(msg, isA<ServiceMessageAcknowledge>());
      expect(msg.id, equals(1));
      final ack = typedAs<ServiceMessageAcknowledge>(msg);
      expect(ack.ackCurrentId, equals(10));
      expect(ack.ackLastReceivedId, equals(5));
    });

    test('JSON round-trip preserves acknowledge fields', () {
      const original = ServiceMessageAcknowledge(
        id: 42,
        ackCurrentId: 100,
        ackLastReceivedId: 50,
      );

      final json = original.toJson();
      final reconstructed = ServiceMessage.fromJson(json);

      expect(reconstructed, equals(original));
      final ack = typedAs<ServiceMessageAcknowledge>(reconstructed);
      expect(
        ack.ackCurrentId,
        equals(original.ackCurrentId),
      );
      expect(
        ack.ackLastReceivedId,
        equals(original.ackLastReceivedId),
      );
    });

    test('JSON with null acknowledge fields', () {
      const msg = ServiceMessageConnectionClose(id: 1);

      final json = msg.toJson();

      expect(json.containsKey('ackCurrentId'), false);
      expect(json.containsKey('ackLastReceivedId'), false);

      final reconstructed = ServiceMessage.fromJson(json);
      expect(reconstructed, isA<ServiceMessageConnectionClose>());
    });

    test('copyWith preserves acknowledge fields', () {
      const original = ServiceMessageAcknowledge(
        id: 1,
        ackCurrentId: 10,
        ackLastReceivedId: 5,
      );

      final copied = original.copyWith();

      expect(copied.ackCurrentId, equals(10));
      expect(copied.ackLastReceivedId, equals(5));
    });

    test('copyWith updates acknowledge fields', () {
      const original = ServiceMessageAcknowledge(
        id: 1,
        ackCurrentId: 10,
        ackLastReceivedId: 5,
      );

      final updated = original.copyWith(ackCurrentId: 20);

      expect(updated.ackCurrentId, equals(20));
      expect(updated.ackLastReceivedId, equals(5));
    });

    test('Equality operator includes acknowledge fields', () {
      const msg1 = ServiceMessageAcknowledge(
        id: 1,
        ackCurrentId: 10,
        ackLastReceivedId: 5,
      );

      const msg2 = ServiceMessageAcknowledge(
        id: 1,
        ackCurrentId: 10,
        ackLastReceivedId: 5,
      );

      const msg3 = ServiceMessageAcknowledge(
        id: 1,
        ackCurrentId: 15, // Different ackCurrentId
        ackLastReceivedId: 5,
      );

      expect(msg1, equals(msg2));
      expect(msg1, isNot(equals(msg3)));
    });

    test('hashCode includes acknowledge fields', () {
      const msg1 = ServiceMessageAcknowledge(
        id: 1,
        ackCurrentId: 10,
        ackLastReceivedId: 5,
      );

      const msg2 = ServiceMessageAcknowledge(
        id: 1,
        ackCurrentId: 10,
        ackLastReceivedId: 5,
      );

      const msg3 = ServiceMessageAcknowledge(
        id: 1,
        ackCurrentId: 15,
        ackLastReceivedId: 5,
      );

      expect(msg1.hashCode, equals(msg2.hashCode));
      expect(msg1.hashCode, isNot(equals(msg3.hashCode)));
    });

    test('toString includes acknowledge fields', () {
      const msg = ServiceMessageAcknowledge(
        id: 1,
        ackCurrentId: 10,
        ackLastReceivedId: 5,
      );

      final str = msg.toString();

      expect(str, contains('ackCurrentId: 10'));
      expect(str, contains('ackLastReceivedId: 5'));
    });

    test('Array request with arrayId', () {
      const msg = ServiceMessageArrayRequest(
        id: 1,
        arrayId: [1, 2, 3],
      );

      final json = msg.toJson();
      final reconstructed = ServiceMessage.fromJson(json);

      expect(reconstructed, isA<ServiceMessageArrayRequest>());
      final request = typedAs<ServiceMessageArrayRequest>(reconstructed);
      expect(request.arrayId, equals([1, 2, 3]));
    });

    test('Connection close message', () {
      const msg = ServiceMessageConnectionClose(id: 5);

      final json = msg.toJson();
      expect(json['reason'], equals('x'));

      final reconstructed = ServiceMessage.fromJson(json);
      expect(reconstructed, isA<ServiceMessageConnectionClose>());
      expect(reconstructed.id, equals(5));
    });

    test('Control message', () {
      const msg = ServiceMessageControl(id: 3);

      final json = msg.toJson();
      expect(json['reason'], equals('c'));

      final reconstructed = ServiceMessage.fromJson(json);
      expect(reconstructed, isA<ServiceMessageControl>());
      expect(reconstructed.id, equals(3));
    });
  });
}
