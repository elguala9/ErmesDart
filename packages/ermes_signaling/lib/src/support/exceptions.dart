library;

import 'package:iermes/iermes.dart';

/// Exception thrown when a signaling operation fails.
class SignalingException extends ErmesException {
  /// Creates the exception with a [message] and optional underlying [cause].
  SignalingException(super.message, [super.cause]);
}
