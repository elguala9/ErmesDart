import 'package:iermes/iermes.dart';

import '../support/exceptions.dart';

/// Runs [action], rethrowing any failure as a [CoreException] described by
/// [message]. The original error is kept as the `cause` and its stack trace is
/// preserved. Centralises the "wrap-and-rethrow" pattern used across the
/// orchestrator's connection lifecycle.
Future<void> guardCoreOp(String message, Future<void> Function() action) async {
  try {
    await action();
  } on ErmesSymmetricNatException {
    rethrow; // permanent, typed failure: callers must see it unwrapped
  } catch (e, stackTrace) {
    Error.throwWithStackTrace(CoreException(message, e), stackTrace);
  }
}
