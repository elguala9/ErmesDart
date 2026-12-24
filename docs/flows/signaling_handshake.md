# Signaling Handshake

Before two peers can exchange messages they must learn each other's
`IdSignaling`, public endpoints and, when encryption is used, public key. They
do so by exchanging a **signal** (§6), then open an SHSP (Single HandShake
Protocol) socket.

`ErmesSignalingHandler` (in `ermes_signaling`) creates signals. An
`IErmesSignalingServer` carries them; the provided one uses Nostr relays, as
described in [ermes-signaling-nostr.md](../rfc/ermes-signaling-nostr.md). The
relay is only a rendezvous and never carries application messages.

## Sequence

```mermaid
sequenceDiagram
    participant A as Alice
    participant STUN as STUN server
    participant SS as Signaling server
    participant B as Bob

    par Alice publishes
        A->>STUN: discover IPv4 / IPv6 endpoints
        STUN-->>A: public address + port per family
        A->>SS: setSignal(Alice's signal)
    and Bob publishes
        B->>STUN: discover IPv4 / IPv6 endpoints
        STUN-->>B: public address + port per family
        B->>SS: setSignal(Bob's signal)
    end
    SS-->>B: getSignal(Alice)
    SS-->>A: getSignal(Bob)
    Note over A,B: each side validates the signal (§6.1)
    Note over A,B: each side derives the first session keys locally<br>(encryption only, no key is transmitted)
    A->>B: SHSP handshake, one per common family
    B->>A: SHSP handshake, one per common family
```

## Signal contents

| Field | Meaning |
|---|---|
| `idSignaling` | stable identifier of the publisher; not key material |
| `publicKey` | ECDH public key; empty when the peer does not encrypt |
| `ipv4` / `ipv4Port` | public IPv4 endpoint, empty when unavailable |
| `ipv6` / `ipv6Port` | public IPv6 endpoint, empty when unavailable |
| `epochTimestampStartConversation` | publish time (seconds since epoch) |
| `epochTimestampExpireConversation` | absolute expiry (start + 600 s) |
| `secondsIntervalOpening` | republish period, default 60 s |
| `secondsIntervalWindow` | reserved in 3.0 (default 10 s); never used to accept or reject |

## Creating a signal

`createSignal()` discovers the endpoints of each family:

- **Both families configured:** each family uses its own STUN handler, in
  parallel. IPv4 is retried up to 5 times with a growing delay; IPv6 gets one
  attempt within 1.5 s, so that a host without IPv6 does not stall. A family
  that is not mapped is left empty.
- **Fallback path** (single family, custom STUN host, or nothing mapped): a
  fresh socket toward the custom STUN server if configured, then the shared STUN
  handler, then the local hostname address.

The local-hostname fallback always yields an address, but that address is not
necessarily reachable from outside.

## Validating a signal

`ErmesSignalValidator` applies the §6.1 rules to every signal, wherever it comes
from. A signal is **rejected** when any of these holds:

| Rule | Condition |
|---|---|
| Invalid period | `secondsIntervalOpening <= 0` |
| Expired | expiry is not later than now |
| Stale | `now - start > 2 * secondsIntervalOpening` |
| Not yet valid | start is more than 30 s in the future (local clock-skew tolerance) |
| Self-signal | `idSignaling` equals our own; addresses are never used for this |
| Regression | older than the last signal accepted for that peer |

## Keeping our signal fresh

A signal must stay valid for as long as the peer runs, also while connected
(§6.1). Two mechanisms cover this:

- **While waiting for a peer:** `OrcPeerSignalWaiter` republishes every half
  `secondsIntervalOpening`.
- **In the background:** `ErmesSignalRepublisher`, started by the first
  `openConnection()`, checks every 60 s. It publishes when the public endpoint
  changed (at most once every 30 s) or when 80% of the republish period has
  elapsed.

A rotated public key is published as part of the rotation itself, see
[encryption.md](encryption.md#public-key-rotation).

## Lower-level API

`processSignal(signal, from, callback)` handshakes over a **single** family,
preferring IPv6, and reports the socket through `SocketReadyCallback`. The
orchestrator does not use it to dial: it opens one Connection per common family,
as described in [connection_establishment.md](connection_establishment.md).
