import 'dart:io';

import 'nat_run_config.dart';
import 'nat_run_exception.dart';
import 'nat_run_report.dart';

/// Returns the git remote to push to, preferring `origin`.
///
/// Throws [NatRunException] when the repository has no remote.
Future<String> detectRemote() async {
  final r = await Process.run('git', ['remote']);
  final remotes = r.stdout
      .toString()
      .split('\n')
      .map((s) => s.trim())
      .where((s) => s.isNotEmpty)
      .toList();
  if (remotes.isEmpty) {
    throw const NatRunException('No git remote configured.');
  }
  return remotes.contains('origin') ? 'origin' : remotes.first;
}

/// Pushes HEAD to the trigger branch. Returns `true` when the ref actually
/// moved (a new workflow run will be created), `false` when the remote was
/// already up to date (no `push` event fires, so no new run).
Future<bool> pushHead(String remote) async {
  reportNote('git push $remote HEAD:$natRunBranch');
  final r = await Process.run('git', ['push', remote, 'HEAD:$natRunBranch']);
  final out = '${r.stdout}${r.stderr}';
  stdout.write(out);
  if (r.exitCode != 0) {
    throw NatRunException(
      'git push failed (exit ${r.exitCode}).',
      exitCode: r.exitCode,
    );
  }
  return !out.contains('up-to-date');
}
