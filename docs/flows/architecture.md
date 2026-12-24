# Protocol Architecture

ErmesDart implements ERMES, a peer-to-peer messaging protocol with optional
end-to-end encryption, specified in
[ermes-protocol.md](../rfc/ermes-protocol.md). Peers discover each other through
a signaling rendezvous, learn their public endpoints with STUN, open a UDP
channel via SHSP (Single HandShake Protocol), agree on a protocol version, and
then exchange reliable, fragmented messages.

This document gives the structural map. The per-flow sequences live in the
sibling documents linked from [README.md](README.md).

## Package layout

Interfaces live in `iermes`; every other package is an implementation that
depends on the interfaces, never the reverse.

```mermaid
flowchart TB
    iermes["iermes<br>(abstract interfaces + types)"]

    subgraph impl["Implementations"]
        core["ermes_core<br>orchestrator, service, repos"]
        signaling["ermes_signaling<br>signaling handler + server,<br>STUN, book service"]
        cipher["ermes_cipher<br>ECDH key exchange, AES ciphers"]
        storage["ermes_storage<br>persistent encrypted storage"]
        idh["ermes_id_handler<br>per-peer id counters"]
        mc["ermes_message_control<br>id tracking, gap detection"]
        init["ermes_core_init<br>DI composition"]
    end

    core --> iermes
    signaling --> iermes
    cipher --> iermes
    storage --> iermes
    idh --> iermes
    mc --> iermes

    core --> signaling
    core --> cipher
    core --> storage
    core --> idh
    core --> mc
    init --> core
```

## Runtime component map

A single `OrcErmes` orchestrator owns the signaling and connection machinery.
Each **Connection** gets its own `ErmesPeer` → `ErmesService` stack. A Connection
is bound to one peer and one address family, so a peer reachable over both IPv4
and IPv6 has two independent stacks (§2, §5).

```mermaid
flowchart TB
    subgraph orchestrator["OrcErmes (orchestrator)"]
        opener["OrcConnectionOpener<br>(publish, wait, dial)"]
        conns["ErmesPeerConnections<br>(one Connection per family)"]
        cont["OrcConnectionContinuity<br>(state kept across reconnects)"]
        rep["ErmesSignalRepublisher"]
        ss["IErmesSignalingServer<br>(relay/rendezvous)"]
        sh["IErmesSignalingHandler<br>(signal → SHSP socket)"]
        book["IErmesBookService<br>(peer registry)"]
    end

    subgraph peer["Connection stack (one per peer and family)"]
        ep["ErmesPeer"]
        svc["ErmesService"]
        send["ErmesSendRepo"]
        read["ErmesReadRepo"]
        neg["ErmesVersionNegotiation"]
        mmc["MissingMessagesController"]
        ackS["AcknowledgeScheduler"]
        ret["ErmesRetransmissionRetention"]
        repo["ErmesRepository : ShspInstance<br>(UDP transport)"]
    end

    subgraph crypto["Encryption"]
        ecdh["ECDHKeyExchangeService"]
        app["OrcSignalCipherApplier<br>(first keys from the signal)"]
        ch["ErmesPeerCipherHandler"]
        cipher["ErmesPeerCipher<br>(encrypt/decrypt + rotation)"]
        rot["ErmesPeerKeyRotator<br>(session key, 1000 messages)"]
        prot["ErmesPubKeyRotator<br>(ECDH key pair, 1 day)"]
    end

    orchestrator --> ep
    ep --> svc
    svc --> send
    svc --> read
    svc --> neg
    svc --> mmc
    svc --> ackS
    send --> ret
    svc --> repo
    send --> repo
    read --> repo

    ep --> rot
    rot --> cipher
    ch --> cipher
    ecdh --> app
    app --> cipher
    prot --> ecdh
    prot --> app
    send -. encrypt .-> cipher
    read -. decrypt .-> cipher
```

## Layered responsibilities

| Layer | Component(s) | Responsibility |
|---|---|---|
| Orchestration | `OrcErmes`, `OrcConnectionOpener`, `ErmesPeerConnections`, `OrcConnectionContinuity` | Open, close and reconnect Connections, keep their state across reconnects |
| Discovery | `IErmesSignalingServer`, `IErmesSignalingHandler`, `ErmesSignalValidator`, `ErmesSignalRepublisher`, STUN | Create, validate and republish signals, discover public endpoints |
| Session | `ErmesPeer`, `ErmesService`, `ErmesVersionNegotiation` | Connection lifecycle, version agreement, dispatch of service messages |
| Reliability | `ErmesSendRepo`, `ErmesReadRepo`, `MissingMessagesController`, `AcknowledgeScheduler`, `ErmesRetransmissionRetention`, `IErmesMessageControlService` | Fragmentation, reassembly, dedup, gap detection, retransmission, eviction |
| Security (optional) | `ECDHKeyExchangeService`, `OrcSignalCipherApplier`, `ErmesPeerCipher`, `ErmesPeerKeyRotator`, `ErmesPubKeyRotator` | Key agreement, symmetric encryption, session-key and public-key rotation |
| Transport | `ErmesRepository` (`ShspInstance`) | UDP send/receive over the SHSP socket |
| Persistence | `IErmesStorageAndCachingMessages` | Keep sent envelopes for retransmission, within the retention window, and received messages |

Sequencing sits **above** encryption: an id is assigned first, then the whole
inner message, id included, is encrypted (§4). Only SHSP and the layers below it
are a mandatory transport; the signaling channel and persistent storage are
replaceable.

## Core interfaces (`iermes`)

`Repository`, `Service`, `Peer`, `Orchestrator`, `SignalingHandler`,
`SignalingServer`, `Storage`, `IdHandler`, `Connection`, `MessageControl`. Each
implementation references only these abstractions, which keeps the transport,
crypto, and storage backends swappable and the suite testable against
interfaces rather than concrete classes.
