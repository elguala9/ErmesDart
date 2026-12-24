import 'dart:async';

/// Default upper bound for [waitUntil] when the caller does not give one.
const Duration defaultWaitUntilTimeout = Duration(seconds: 10);

/// Polling interval used by [waitUntil].
const Duration waitUntilPollInterval = Duration(milliseconds: 10);

/// Polls [condition] every [waitUntilPollInterval] until it returns true.
///
/// Throws a [TimeoutException] naming [description] when [timeout] elapses
/// first, so a missed condition fails at the wait instead of at the
/// following assertion.
Future<void> waitUntil(
  bool Function() condition, {
  Duration timeout = defaultWaitUntilTimeout,
  String? description,
}) async {
  final end = DateTime.now().add(timeout);
  while (!condition()) {
    if (!DateTime.now().isBefore(end)) {
      throw TimeoutException(
        'waitUntil timed out: ${description ?? 'condition not met'}',
        timeout,
      );
    }
    await Future<void>.delayed(waitUntilPollInterval);
  }
}
