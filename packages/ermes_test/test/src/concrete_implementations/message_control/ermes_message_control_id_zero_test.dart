import 'package:ermes_message_control/ermes_message_control.dart';
import 'package:test/test.dart';

/// Tests that id 0, the first id of a connection, is tracked like any other
/// (RFC section 9.1).
void testErmesMessageControlIdZero() {
  group('ErmesMessageControlRepository id 0', () {
    late ErmesMessageControlRepository repo;

    setUp(() {
      repo = ErmesMessageControlRepository();
    });

    test('ids 1 and 2 first: id 0 is missing, nothing contiguous', () {
      repo
        ..idArrived(1)
        ..idArrived(2);
      expect(repo.getMissingIds(), equals([0]));
      expect(repo.isMissing(0), isTrue);
      expect(repo.getLastReceivedId(), isNull);
      expect(repo.highestContiguousId, isNull);
    });

    test('late id 0 makes everything contiguous', () {
      repo
        ..idArrived(1)
        ..idArrived(2)
        ..idArrived(0);
      expect(repo.getMissingIds(), isEmpty);
      expect(repo.getLastReceivedId(), equals(2));
    });

    test('missing id 0 notifies the callback', () {
      List<int>? requested;
      repo
        ..setCallbackIdsToRequest((ids) async => requested = ids)
        ..idArrived(1);
      expect(requested, equals([0]));
    });

    test('counterpart current id before any arrival includes id 0', () {
      repo.counterpartCurrentId(2);
      expect(repo.getMissingIds(), equals([0, 1, 2]));
      expect(repo.getLastReceivedId(), isNull);
    });
  });
}

void main() {
  testErmesMessageControlIdZero();
}
