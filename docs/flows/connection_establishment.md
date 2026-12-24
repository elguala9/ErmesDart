# Connection Establishment

This document covers the **orchestrator-level** flow that turns a call to
`OrcErmes.openConnection(peerId)` into live Connections. Signal contents and
validation are described in [signaling_handshake.md](signaling_handshake.md).

A **Connection** is bound to one peer **and one address family** (§2). Two
peers reachable over both IPv4 and IPv6 hold two independent Connections, each
with its own id sequence, session keys and retransmission state. Failure of one
family does not affect the other (§5).

`OrcConnectionOpener` drives the flow: publish our signal, wait for the peer's,
dial every common family, and watch for a fresher signal so we can re-dial
against a more recent NAT mapping.

## Sequence

```mermaid
sequenceDiagram
    participant App as Application
    participant Orc as OrcErmes / OrcConnectionOpener
    participant SH as ErmesSignalingHandler
    participant SS as Signaling server (relay)
    participant Peer as Remote peer

    App->>Orc: openConnection(peerId)

    Note over Orc,SS: 1. publish our signal
    Orc->>SH: createSignal(peerId, publicKey, idSignaling)
    SH-->>Orc: SignalErmes (STUN endpoints, validity window)
    Orc->>SS: setSignal(ourSignal, peerId)

    Note over Orc,SS: 2. wait for a usable peer signal
    loop every 1s, up to 60 attempts
        Orc->>SS: getSignal(peerId)
        SS-->>Orc: signal, validated per §6.1 (else retry)
        Orc->>SS: republish ourSignal when half its period has elapsed
    end

    Note over Orc,Peer: 3. dial each common address family
    par IPv4 Connection
        Orc->>Peer: SHSP handshake over the IPv4 socket
    and IPv6 Connection
        Orc->>Peer: SHSP handshake over the IPv6 socket
    end

    Note over Orc,Peer: 4. watch for a fresher signal (≤5s, poll 500ms)
    alt fresher peer signal arrives
        Orc->>Peer: dispose the dialed Connections and re-dial
    else a Connection is live, or the budget ends
        Orc-->>App: openConnection completes
    end

    Note over Orc,Peer: 5. per Connection, once its transport is open
    Orc->>Peer: version advert (reason v)
    Peer-->>Orc: version advert (reason v)
    Note over Orc,Peer: data and chunk messages may now flow
```

Step 5 runs independently of step 4: it starts on each Connection as soon as
its transport opens. Messages sent earlier wait for the version agreement.

## Steps

1. **Publish.** `publishOwnSignal()` creates a signal with our current public
   endpoints and writes it to the relay.
2. **Wait for the peer signal.** `OrcPeerSignalWaiter` polls every second, up to
   60 attempts, and accepts only a signal that passes the §6.1 rules. While
   waiting it republishes our own signal every half `secondsIntervalOpening`, so
   two peers waiting on each other always see a live counterpart. If no usable
   signal appears, the open fails.
3. **Dial.** `dialAll()` creates one `ErmesPeer` for each family that our signal
   advertises, the peer's signal carries, and that is not already live. For
   each one it:
   - restores the state kept for that Connection, if any (see
     [Reconnect](#reconnect));
   - derives the first session keys from the signal's public key, when
     encryption is enabled (see [encryption.md](encryption.md));
   - calls `ErmesPeer.initialize()`, which wires the listeners and starts the
     session-key rotator.

   A family that fails is dropped without affecting the other. The call fails
   only when no family can be established.
4. **Watch for a fresher signal.** `OrcFresherSignalWatcher` polls every 500 ms
   for up to 5 s (or `connectionTimeoutMs`, whichever is shorter). A newer
   signal means a newer NAT mapping, so the opener re-dials against it.
5. **Negotiate the version.** See below.

`send()` uses the preferred live family, IPv6 first. There is no merging of the
two message streams.

## Version negotiation

Each peer's first service message on a new connection advertises the highest
version it supports (§7.1, §7.2).

```mermaid
flowchart TB
    open["transport open"] --> adv["send advert (v, ack=false)<br>every 250 ms"]
    adv --> got{"counterpart advert<br>within 10 s?"}
    got -->|no| fail["permanent failure<br>→ close"]
    got -->|yes| major{"same major X?"}
    major -->|no| fail
    major -->|yes| ok["adopt the lower minor Y<br>and its fixed parameters (§7.5)"]
    ok --> data["data and chunks allowed"]
```

- The advert also announces our id sequence, see
  [Counterpart restart](#counterpart-restart).
- An advert with `ack=false` is answered with our own advert, `ack=true`.
- Until the version is agreed, every other message is held, in both directions.
- Afterwards, an envelope whose `v` differs from the negotiated version is a
  protocol violation and is dropped.

## Static signals

A peer signal obtained out of band can be passed as `staticPeerSignal` (§6.2).
It goes through the same validation, then is dialed directly without reading or
writing the relay on that dial.

## Reconnect

A disconnect triggers `handlePeerDisconnect()`, which calls `openConnection()`
again up to 3 times, with an exponential delay (1 s, 2 s, 4 s). When the
attempts run out, the disconnect is reported to the
application.

A reconnect **continues the same Connection** (§5). It replaces only the SHSP
transport:

| Kept across a reconnect | Held by |
|---|---|
| Outbound id sequence | `OrcConnectionContinuity` |
| Inbound gap tracking | `OrcConnectionContinuity` |
| Partially reassembled `refId` groups | `OrcConnectionContinuity` |
| Sent envelopes awaiting acknowledge | storage, keyed per peer and family |
| Session keys | `ErmesPeerCipherHandler`, keyed per peer and family |

On a re-dial, `OrcSignalCipherApplier` derives the outbound key from the signal
again; earlier decrypt keys stay in the key ring.

An explicit close drops this state, so a later open starts a new Connection.

### Counterpart restart

Each peer names its outbound id sequence with a random **epoch**
(`ErmesSequenceEpoch`), kept as long as the sequence and announced in the
version advert with `firstId`. `ErmesSequenceSync` compares it with the last one
seen, before the advert's id is recorded:

```mermaid
flowchart TB
    adv["advert received"] --> has{"epoch and firstId<br>present?"}
    has -->|no| legacy["leave the state alone"]
    has -->|yes| cmp{"epoch"}
    cmp -->|same| cont["continue"]
    cmp -->|new| reset["reset the inbound state:<br>gaps, refId groups, seen hashes<br>expect firstId next"]
    cmp -->|already replaced| drop["drop the advert"]
```

- This works with and without encryption, on a re-dial or on a transport that is
  still live, and also when only one side closed the Connection.
- Our own outbound sequence is never reset. Ids are therefore not reused, and
  two peers cannot keep resetting each other.
- Messages sent before the restart and never received are not recovered.
- For a counterpart that never advertised an epoch, a signal with a different
  public key is still taken as a restart.

## Unsupported networks

Symmetric NAT and blocked UDP are out of scope, and there is no relay fallback
for application data (§5). `OrcSymmetricNatDetector` can flag a peer as
permanently unreachable after a number of consecutive failed dials, raising
`ErmesSymmetricNatException`. It is **off by default**, because a long outage
looks the same as a symmetric NAT; enable it with
`ErmesInjector.symmetricNatMaxFailedAttempts`.
