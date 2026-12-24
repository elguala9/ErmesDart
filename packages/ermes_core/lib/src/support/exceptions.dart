library;

import 'package:iermes/iermes.dart';

/// Exception thrown when a core (ermes_core) operation fails.
class CoreException extends ErmesException {
  /// Creates the exception with a [message] and optional underlying [cause].
  CoreException(super.message, [super.cause]);
}
