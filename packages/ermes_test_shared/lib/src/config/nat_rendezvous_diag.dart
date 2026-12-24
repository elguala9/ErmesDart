import '../bootstrap/nat_stun_wire.dart';
import 'nat_diag.dart' show probeExternalAddress;
import 'nat_log.dart';
import 'nat_rendezvous_window.dart';

/// Logs per-attempt NAT diagnostics: our current reflexive port (and whether
/// it churned since [previous]) plus where we sit in the dial window. Returns
/// the freshly probed address so the caller can track drift across attempts.
/// Best-effort — a failed probe leaves the previous value untouched.
Future<StunAddress?> logPunchDiag(
  String tag,
  int attempt,
  RendezvousWindow window,
  StunAddress? previous,
) async {
  final ext = await probeExternalAddress();
  final drift = (previous != null && ext != null && previous.port != ext.port)
      ? ' (CHANGED from ${previous.ip}:${previous.port})'
      : '';
  final here = ext == null ? 'n/a' : '${ext.ip}:${ext.port}';
  final pos = nowEpochSeconds() % window.periodSec;
  natLog(
    '[$tag] DIAG attempt $attempt: ourExternal=$here$drift '
    'windowPos=${pos}s/${window.periodSec}s',
  );
  return ext ?? previous;
}
