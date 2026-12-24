import 'dart:io';

import 'nat_run_config.dart';
import 'nat_run_exception.dart';
import 'nat_run_report.dart';
import 'process_runner.dart';

/// Ids of the most recent runs of the trigger workflow on the trigger branch,
/// newest first. An empty list means no run exists yet.
Future<List<int>> latestRunIds({int limit = 1}) async {
  final out = await ghCapture([
    'run',
    'list',
    '--workflow=$natRunWorkflow',
    '--branch=$natRunBranch',
    '--limit=$limit',
    '--json',
    'databaseId',
    '-q',
    '.[].databaseId',
  ]);
  return out
      .split('\n')
      .map((s) => s.trim())
      .where((s) => s.isNotEmpty)
      .map(int.parse)
      .toList();
}

/// Branch already at HEAD: no new run was triggered, so attach to the most
/// recent existing run instead of waiting forever for a fresh one.
///
/// Throws [NatRunException] when [prior] is empty (no run to attach to).
Future<int> useExistingRun(List<int> prior) async {
  if (prior.isEmpty) {
    throw const NatRunException(
      'Branch "$natRunBranch" already up to date but no run exists.\n'
      'Re-run the last one: gh run rerun <id>  (or push a commit).',
    );
  }
  reportNote('branch up to date; attaching to existing run ${prior.first}');
  return prior.first;
}

/// Polls until a run not present in [prior] registers, returning its id.
///
/// Throws [NatRunException] after [natRunPollAttempts] unsuccessful polls.
Future<int> awaitNewRun(List<int> prior) async {
  stdout.write('    - waiting for the run to register');
  for (var i = 0; i < natRunPollAttempts; i++) {
    final ids = await latestRunIds();
    if (ids.isNotEmpty && !prior.contains(ids.first)) {
      stdout.writeln(' done.');
      return ids.first;
    }
    stdout.write('.');
    await Future<void>.delayed(natRunPollInterval);
  }
  stdout.writeln();
  throw const NatRunException(
    'Timed out waiting for a new run on "$natRunBranch".\n'
    'Check: gh run list --workflow=$natRunWorkflow --branch=$natRunBranch',
  );
}

/// Streams the run live via `gh run watch`, then returns its authoritative
/// PASS/FAIL result.
Future<bool> watchRun(int runId) async {
  reportNote('watching run $runId (live)...');
  await ghStream(['run', 'watch', '$runId', '--exit-status']);
  // `gh run watch` exit status is unreliable when attaching to an already
  // running job, so derive PASS/FAIL from the authoritative run conclusion.
  return runSucceeded(runId);
}

/// Returns `true` when the run's conclusion is `success`.
Future<bool> runSucceeded(int runId) async {
  final conclusion = await ghCapture([
    'run',
    'view',
    '$runId',
    '--json',
    'conclusion',
    '-q',
    '.conclusion',
  ]);
  return conclusion == 'success';
}
