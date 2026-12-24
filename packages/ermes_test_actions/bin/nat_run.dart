import 'dart:io';

import 'package:ermes_test_actions/ermes_test_actions.dart';

/// One-shot launcher for the GitHub Actions NAT test.
///
/// Pushes the current commit to the `nat-test` branch (which triggers
/// `.github/workflows/nat-test.yml`), waits for the freshly created run,
/// streams its progress live, downloads both peer logs and prints a
/// PASS/FAIL summary. Its own exit code mirrors the run result. Every phase
/// is announced with a numbered banner (see `nat_run_report.dart`).
///
/// Usage: dart run packages/ermes_test_actions/bin/nat_run.dart [remote]
///   remote  git remote to push to (default: auto-detected, prefers `origin`)
///
/// Requires the GitHub CLI (`gh`) authenticated with `workflow` scope.
Future<void> main(List<String> args) async {
  try {
    final ok = await runNatTest(args);
    stdout.writeln(ok ? '\n==> NAT TEST PASSED' : '\n==> NAT TEST FAILED');
    exitCode = ok ? 0 : 1;
  } on NatRunException catch (e) {
    stderr.writeln(e.message);
    exitCode = e.exitCode;
  }
}
