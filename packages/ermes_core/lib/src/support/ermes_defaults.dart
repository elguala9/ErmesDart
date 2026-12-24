// Default values shared by the ermes_core factories and repositories.
// Change a default here rather than at each call site.

/// Default time budget, in milliseconds, for establishing a connection.
const int defaultConnectionTimeoutMs = 30000;

/// Default maximum message size, in bytes, of a send.
const int defaultMaxSize = 1024;

/// Default capacity of the not-read queue and the peer offline queue.
const int defaultBufferSize = 100;

/// Default port of the STUN server used by test wiring.
const int defaultStunPort = 19302;

/// Host of the local STUN server used by test wiring.
const String defaultLocalStunHost = 'localhost';

/// Short connection timeout, in milliseconds, used by test wiring.
const int defaultTestConnectionTimeoutMs = 5000;

/// Pause, in milliseconds, after each UDP dispatch so the OS can flush the
/// socket buffer on large fragmented messages.
const int defaultUdpFlushDelayMs = 1;

/// Settle delay, in milliseconds, before a connection is reopened or a dial
/// loop polls again.
const int defaultSettleDelayMs = 100;

/// Interval, in milliseconds, at which a fresher peer signal is polled.
const int defaultConfirmPollIntervalMs = 500;

/// Offset, in bytes, subtracted from the chunk budget of a send. It is a
/// fixed allowance kept so that existing fragment sizes are unchanged; it is
/// not derived from `maxHeader`.
const int sendChunkBudgetOffsetBytes = 300;
