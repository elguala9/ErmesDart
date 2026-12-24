import 'nat_run_config.dart';
import 'nat_run_git.dart';
import 'nat_run_report.dart';
import 'nat_run_watch.dart';

/// Runs the whole NAT test flow and returns `true` when the run succeeded.
///
/// Failures are thrown as [NatRunException]; the caller decides how to report
/// them and which exit code to use.
Future<bool> runNatTest(List<String> args) async {
  final log = StepLog(natRunPhases.length)..step(natRunPhases[0]);
  final remote = args.isNotEmpty ? args.first : await detectRemote();
  reportNote('remote: $remote');

  log.step(natRunPhases[1], 'branch "$natRunBranch"');
  final prior = await latestRunIds();
  reportNote(
    prior.isEmpty ? 'no previous run found' : 'previous run id: ${prior.first}',
  );
  final pushed = await pushHead(remote);

  log.step(natRunPhases[2]);
  final runId = pushed ? await awaitNewRun(prior) : await useExistingRun(prior);
  reportNote('run id: $runId');
  await printRunUrl(runId);

  log.step(natRunPhases[3]);
  final ok = await watchRun(runId);

  log.step(natRunPhases[4]);
  await printJobStatus(runId);

  log.step(natRunPhases[5]);
  await collectLogs(runId);
  return ok;
}

/// Downloads the run's artifacts into `nat-test-logs/<runId>` and prints the
/// peer logs (or the full job log when no artifact landed).
Future<void> collectLogs(int runId) async {
  final dir = 'nat-test-logs/$runId';
  await downloadArtifacts(runId, dir);
  await showLogs(dir, runId);
}
