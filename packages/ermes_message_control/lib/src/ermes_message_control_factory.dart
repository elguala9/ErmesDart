import 'package:iermes/iermes.dart';

import 'ermes_message_control_repository.dart';
import 'ermes_message_control_service.dart';

/// Factory for the message control repository and service.
class ErmesMessageControlFactory {
  /// Private constructor to prevent instantiation of this static factory.
  ErmesMessageControlFactory._();

  /// Creates a message control service wired to the given [repository].
  static ErmesMessageControlService createService(
    IErmesMessageControlRepository repository,
  ) => ErmesMessageControlService(repository);

  /// Creates a standalone message control repository.
  static ErmesMessageControlRepository createRepository() =>
      ErmesMessageControlRepository();

  /// Creates and wires together a repository and its service, returning both.
  static (ErmesMessageControlRepository, ErmesMessageControlService)
  createBoth() {
    final repo = createRepository();
    final service = createService(repo);
    return (repo, service);
  }
}
