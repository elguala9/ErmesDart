import 'dart:io';

import 'nat_run_exception.dart';

/// Runs `gh` with [args] and returns its trimmed stdout.
///
/// Throws [NatRunException] when `gh` exits with a non-zero code, so a
/// failed query is never mistaken for an empty answer.
Future<String> ghCapture(List<String> args) async {
  final r = await Process.run('gh', args, runInShell: true);
  if (r.exitCode != 0) {
    throw NatRunException(
      'gh ${args.join(' ')} failed (exit ${r.exitCode}): ${r.stderr}'.trim(),
    );
  }
  return r.stdout.toString().trim();
}

/// Runs `gh` with inherited stdio so its output streams live to the console.
/// Returns the exit code; callers decide whether it matters.
Future<int> ghStream(List<String> args) async {
  final p = await Process.start(
    'gh',
    args,
    mode: ProcessStartMode.inheritStdio,
    runInShell: true,
  );
  return p.exitCode;
}
