/// Shared parameters for the two-peer NAT traversal test.
///
/// Both [nat_peer_a] and [nat_peer_b] import these so the initiator and
/// the responder agree on how many messages to expect and how long to
/// wait before declaring failure. Every bound is deliberately strict.
class NatTestProtocol {
  /// Private constructor: this class only exposes static constants.
  const NatTestProtocol._();

  /// Number of `testData` messages the initiator sends and the responder
  /// must acknowledge.
  static const int messageCount = 5;

  /// Wall-clock budget for the rendezvous before giving up, kept below the CI
  /// job timeout so the process exits with its own diagnostics.
  static const Duration rendezvousBudget = Duration(minutes: 6);

  /// Legacy fixed delay between rendezvous attempts, superseded by the
  /// interval-window pacing. Retained for reference / fallback experiments.
  static const Duration rendezvousRetryInterval = Duration(seconds: 20);

  /// Fallback rendezvous-window period in seconds; mirrors
  /// `SignalErmes.secondsIntervalOpening`. Peers align to `epoch % period`.
  static const int windowPeriodSeconds = 60;

  /// Fallback rendezvous-window open length in seconds; mirrors
  /// `SignalErmes.secondsIntervalWindow`.
  static const int windowOpenSeconds = 10;

  /// Grace period the initiator waits before its first attempt so the
  /// responder can publish its signal first.
  static const Duration initiatorStartupGrace = Duration(seconds: 15);

  /// How long the rendezvous floods `rendezvousPing` after a local dial,
  /// waiting for the peer's pong. Generous to outlast the start-time skew.
  static const Duration rendezvousConfirmWindow = Duration(seconds: 20);

  /// Per-attempt confirm window when a punch lands but no round trip yet.
  /// Kept under one [windowPeriodSeconds] so both peers share the same parity.
  static const Duration rendezvousReconfirmWindow = Duration(seconds: 25);

  /// Cadence of the `rendezvousPing` flood during the confirm window.
  static const Duration rendezvousPingInterval = Duration(milliseconds: 500);

  /// Cadence of the low-rate keep-warm ping between synchronized windows, so
  /// the shared socket's NAT mapping does not go cold.
  static const Duration rendezvousKeepWarmInterval = Duration(seconds: 5);

  /// How long the initiator waits for the responder's `ready` handshake.
  static const Duration readyTimeout = Duration(minutes: 5);

  /// How often the responder re-sends `ready` until the first `testData`.
  static const Duration readyResendInterval = Duration(seconds: 3);

  /// How long the initiator waits for all ACKs after sending the batch.
  static const Duration ackTimeout = Duration(seconds: 90);

  /// How long the responder waits for the full sequence and endOfTests.
  static const Duration responderExchangeTimeout = Duration(minutes: 3);

  // --- network-change scenario -----------------------------------------------

  /// Value of `NAT_SCENARIO` that selects the sustained network-change variant.
  static const String networkChangeScenario = 'network-change';

  /// Cadence of the steady `testData`/`ack` heartbeat once connected.
  static const Duration heartbeatInterval = Duration(seconds: 2);

  /// Acknowledged heartbeats required before the exchange is declared steady.
  static const int preBreakHeartbeats = 3;

  /// Freshly acknowledged heartbeats required after the swap to declare the
  /// exchange resumed.
  static const int postReconnectHeartbeats = 3;

  /// Silence that counts as the link being down (four missed heartbeats).
  static const Duration linkSilenceThreshold = Duration(seconds: 8);

  /// Wall-clock budget from break detection to a resumed exchange.
  static const Duration reconnectBudget = Duration(minutes: 5);

  /// How long a peer keeps heartbeating while waiting for the network change.
  static const Duration breakWaitBudget = Duration(minutes: 5);

  /// Stable, greppable line the responder prints once the steady exchange is
  /// running; the driver script waits for this text before swapping networks.
  static const String steadyExchangeMarker = 'STEADY EXCHANGE LIVE;';

  // --- encryption scenarios (P3) ---------------------------------------------

  /// Value of `NAT_SCENARIO` that selects the encrypted burst exchange.
  static const String encryptedScenario = 'encrypted';

  /// Value of `NAT_SCENARIO` that selects the mid-session key-rotation variant.
  static const String rekeyScenario = 'rekey';

  /// Value of `NAT_SCENARIO` that selects the signal-derived-cipher variant.
  static const String signalCipherScenario = 'signal-cipher';

  /// Cadence of the plaintext handshake frames until both sides can encrypt.
  static const Duration handshakeFrameInterval = Duration(milliseconds: 500);

  /// Wall-clock budget for the cipher handshake once the peers are connected.
  static const Duration handshakeBudget = Duration(minutes: 3);

  /// Extra confirmation frames sent after a peer can encrypt, so the last
  /// "decrypt ready" reaches a peer still finishing its handshake.
  static const int handshakeLingerFrames = 3;

  /// Encrypted heartbeats the rekey initiator sends BEFORE rotating the key.
  static const int rekeyBeforeMessages = 5;

  /// Encrypted heartbeats the rekey initiator sends AFTER rotating the key.
  static const int rekeyAfterMessages = 5;

  /// Stable, greppable line the encrypted/rekey responder prints once the
  /// cipher is established and encrypted heartbeats are flowing.
  static const String cipherReadyMarker = 'CIPHER EXCHANGE LIVE;';
}
