import 'package:ermes_message_control/ermes_message_control.dart';
import 'package:test/test.dart';

void testErmesMessageControlFactory() {
  group('ErmesMessageControlFactory', () {
    test('createRepository should create a valid repository', () {
      final repo = ErmesMessageControlFactory.createRepository();
      expect(repo, isNotNull);
      expect(repo.getLastReceivedId(), isNull);
    });

    test('createService should create service with given repository', () {
      final repo = ErmesMessageControlFactory.createRepository();
      final service = ErmesMessageControlFactory.createService(repo);
      expect(service, isNotNull);
      expect(service.getLastReceivedId(), isNull);
    });

    test('createBoth should create repository and service', () {
      final (repo, service) = ErmesMessageControlFactory.createBoth();
      expect(repo, isNotNull);
      expect(service, isNotNull);
      expect(service.getLastReceivedId(), isNull);
    });

    test('createBoth should wire service to repository', () {
      final (repo, service) = ErmesMessageControlFactory.createBoth();
      service
        ..idArrived(0)
        ..idArrived(1)
        ..idArrived(5);

      expect(repo.getLastReceivedId(), equals(1));
      expect(repo.numberOfMissingIds(), equals(3));
      expect(service.numberOfMissingIds(), equals(3));
    });

    test('createService returns independent services for two repositories',
        () {
      final repoA = ErmesMessageControlFactory.createRepository();
      final repoB = ErmesMessageControlFactory.createRepository();
      final serviceA = ErmesMessageControlFactory.createService(repoA)
        ..idArrived(0)
        ..idArrived(1);
      ErmesMessageControlFactory.createService(repoB).idArrived(9);

      expect(serviceA.getLastReceivedId(), equals(1));
      expect(repoB.getLastReceivedId(), isNull);
    });
  });
}

void main() {
  testErmesMessageControlFactory();
}
