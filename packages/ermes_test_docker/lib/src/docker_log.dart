/// Prefixed stdout logging for the Docker peers.
///
/// stdout is the designated transport for logs read by the test orchestrator,
/// so this is the single place where the CLI prints.
void dockerLog(String peer, String message) {
  // ignore: avoid_print
  print('[${peer.toUpperCase()}] $message');
}
