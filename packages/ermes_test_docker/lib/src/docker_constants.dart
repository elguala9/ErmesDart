/// Directory inside the container where per-peer result JSON files are written.
const String dockerOutputDir = '/output';

/// How long Alice waits for both ACKs before failing the ACK check.
const Duration dockerAckTimeout = Duration(seconds: 15);

/// How long a receiving peer waits for END_OF_TESTS before failing.
const Duration dockerEndOfTestsTimeout = Duration(minutes: 5);

/// Grace period Alice gives the END_OF_TESTS frames before tearing down.
const Duration dockerSettleDelay = Duration(seconds: 2);
