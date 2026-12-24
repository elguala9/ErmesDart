import 'package:iermes/iermes.dart';
import 'package:test/test.dart';

void main() {
  group('iermes parse failures use the ErmesException hierarchy', () {
    test('MessageType.fromJson rejects an unknown type tag', () {
      expect(
        () => MessageType.fromJson(<String, dynamic>{
          'type': 'bogus',
          'message': <String, dynamic>{},
        }),
        throwsA(isA<ErmesSerializationException>()),
      );
    });

    test('ServiceMessage.fromJson rejects an unknown reason', () {
      expect(
        () => ServiceMessage.fromJson(<String, dynamic>{
          'id': 1,
          'reason': 'zz',
        }),
        throwsA(isA<ErmesSerializationException>()),
      );
    });

    test('StorageSymmetricKeyType.fromJson rejects a missing expiration', () {
      expect(
        () => StorageSymmetricKeyType.fromJson(<String, dynamic>{
          'key': 'k',
          'idPeer': 'p',
        }),
        throwsA(isA<ErmesSerializationException>()),
      );
    });

    test('parse failures are catchable through the ErmesException root', () {
      expect(
        () => MessageType.fromJson(<String, dynamic>{
          'type': 'bogus',
          'message': <String, dynamic>{},
        }),
        throwsA(isA<ErmesException>()),
      );
    });
  });
}
