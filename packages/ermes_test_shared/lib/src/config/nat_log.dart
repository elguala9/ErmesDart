// stdout is the test transport in CI; printing is intentional.
// ignore_for_file: avoid_print

/// Writes one diagnostic [message] line to stdout, the CI test transport.
void natLog(String message) => print(message);
