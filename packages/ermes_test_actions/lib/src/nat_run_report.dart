// Step-by-step console reporting for the GitHub Actions NAT-test driver.
//
// Every phase of `nat_run` is announced with a numbered banner so the live
// console makes the whole flow auditable, and the per-peer logs are always
// surfaced — falling back to the run's full job log when artifact download
// is unavailable (e.g. a `gh` auth 401). stdout is the only transport.

import 'dart:io';

import 'process_runner.dart';

const _downloadAttempts = 2;
const _downloadRetryDelay = Duration(seconds: 3);

/// Numbered phase banners; the total is supplied by the caller's phase list.
class StepLog {
  StepLog(this.total);

  final int total;
  int _current = 0;

  /// Prints the next numbered phase banner, with an optional one-line detail.
  void step(String title, [String? detail]) {
    _current++;
    stdout.writeln('\n==> [$_current/$total] $title');
    if (detail != null) {
      stdout.writeln('    $detail');
    }
  }
}

/// Prints an indented sub-point under the current step.
void reportNote(String message) => stdout.writeln('    - $message');

/// Prints the run's web URL so the user can open it and watch live.
Future<void> printRunUrl(int runId) async {
  final url = await ghCapture([
    'run',
    'view',
    '$runId',
    '--json',
    'url',
    '-q',
    '.url',
  ]);
  reportNote('open live: $url');
}

/// Prints the run's overall status/conclusion and one line per job.
Future<void> printJobStatus(int runId) async {
  final summary = await ghCapture([
    'run',
    'view',
    '$runId',
    '--json',
    'status,conclusion',
    '-q',
    r'"run: status=\(.status) conclusion=\(.conclusion // "pending")"',
  ]);
  reportNote(summary);
  final jobs = await ghCapture([
    'run',
    'view',
    '$runId',
    '--json',
    'jobs',
    '-q',
    r'.jobs[] | "job \(.name): \(.status)/\(.conclusion // "pending")"',
  ]);
  for (final line in jobs.split('\n').where((l) => l.trim().isNotEmpty)) {
    reportNote(line);
  }
}

/// Downloads the run's artifacts into [dir], retrying once. Returns true when
/// at least one `.log` file landed.
Future<bool> downloadArtifacts(int runId, String dir) async {
  for (var attempt = 1; attempt <= _downloadAttempts; attempt++) {
    reportNote('attempt $attempt: gh run download $runId --dir $dir');
    await ghStream(['run', 'download', '$runId', '--dir', dir]);
    if (_hasLogs(dir)) {
      return true;
    }
    if (attempt < _downloadAttempts) {
      final secs = _downloadRetryDelay.inSeconds;
      reportNote('no logs downloaded yet; retrying in ${secs}s...');
      await Future<void>.delayed(_downloadRetryDelay);
    }
  }
  return _hasLogs(dir);
}

/// Prints every downloaded `.log` file; when none are present (artifact
/// download denied or empty), falls back to the run's full job log so the
/// per-peer output is never lost.
Future<void> showLogs(String dir, int runId) async {
  final logs = _logFiles(dir);
  if (logs.isEmpty) {
    reportNote('no artifact logs found; falling back to full run log...');
    await ghStream(['run', 'view', '$runId', '--log']);
    return;
  }
  for (final f in logs) {
    stdout
      ..writeln('\n===== ${f.path} =====')
      ..writeln(f.readAsStringSync());
  }
}

/// Returns every `.log` file found recursively under [dir]; empty when the
/// directory is missing.
List<File> _logFiles(String dir) {
  final d = Directory(dir);
  if (!d.existsSync()) {
    return <File>[];
  }
  return d
      .listSync(recursive: true)
      .whereType<File>()
      .where((f) => f.path.endsWith('.log'))
      .toList();
}

/// Whether [dir] contains at least one `.log` file.
bool _hasLogs(String dir) => _logFiles(dir).isNotEmpty;
