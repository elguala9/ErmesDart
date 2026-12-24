# Message Lifecycle

This document describes how application data travels from `OrcErmes.send()` on
the sender to the message callbacks on the receiver. Two pipelines are
involved: the **send pipeline** (`ErmesSendRepo`) and the **receive pipeline**
(`ErmesReadRepo`), coordinated on each side by `ErmesService`.

## High-level overview

```mermaid
sequenceDiagram
    participant App as Application
    participant Svc as ErmesService
    participant Send as ErmesSendRepo
    participant Net as Transport (UDP/SHSP)
    participant Read as ErmesReadRepo (peer)
    participant PSvc as ErmesService (peer)
    participant PApp as Application (peer)

    App->>Svc: send(data)
    Svc->>Send: send(data)
    Note over Send: fragment? → assign id → hash → encrypt?
    Send->>Net: envelope bytes (1..N)
    Note over Send: persist the exact bytes
    Net->>Read: bytes arrive
    Note over Read: decode → verify → deduplicate → route
    Read->>PSvc: service message
    Read->>PApp: data message (reassembled if fragmented)
```

## Send pipeline — `ErmesSendRepo`

1. **Fragment if needed.** See [Fragmentation](#fragmentation).
2. **Assign ids.** Each data, chunk or service message takes the next id of the
   Connection's sequence.
3. **Build the envelope (`buildMessageRoot`).** The inner `{type, message}` is
   serialized and hashed; then, if there is a current outbound key, it is
   encrypted (see [encryption.md](encryption.md)). A batch is encrypted under
   one key as soon as its ids are assigned.
4. **Wait for version negotiation.** Everything except a version advert is held
   until the version is agreed. If negotiation fails nothing is sent.
5. **Dispatch and persist (`_storeAndSend`).** The envelope is serialized once,
   sent, and stored by id. Storing the exact bytes is what makes a resend
   bit-for-bit identical (§9.5). A 1 ms pause after each send lets the OS flush
   the UDP socket buffer.

Listeners fire around each step (`onMessageSending` / `onMessageSent`); the
session-key rotator counts sent envelopes through the latter.

### Fragmentation

A datagram handed to the transport never exceeds **1100 bytes**
(`ermesMaxDatagramBytes`), so it is not fragmented at the IP layer (§7.3).

The raw bytes that fit are not a constant, because base64 and encryption add
overhead. `ErmesDatagramSizer` therefore measures a worst-case serialized chunk,
in the current cipher state, on each send. A payload larger than the resulting
size is split.

Splitting happens **before** encryption: each `ChunkMessage` is an independent
message with its own `id`, envelope, integrity value and digest. Chunks of one
logical message share a `refId` (UUID v4) and take a contiguous block of ids.

## Receive pipeline — `ErmesReadRepo`

```mermaid
flowchart TB
    in["bytes arrive"] --> env{"valid envelope?<br>(v, field presence)"}
    env -->|no| drop["drop"]
    env -->|yes| dec{"decryptable?<br>(encrypted only)"}
    dec -->|no| drop
    dec -->|yes| hash{"integrity value<br>matches?"}
    hash -->|no| drop
    hash -->|yes| dup{"already seen?"}
    dup -->|yes| drop
    dup -->|no| bounds{"id within the<br>key's bounds?"}
    bounds -->|no| drop
    bounds -->|yes| ver{"negotiated<br>version?"}
    ver -->|no| drop
    ver -->|yes| book["record id, store"]
    book --> route["route by type"]
```

1. **Decode and verify (`decodeMessageEnvelope`).** The envelope is parsed and,
   if needed, decrypted. The integrity value is recomputed on the plaintext, and
   a mismatch discards the envelope (§7.1). Invalid datagrams are dropped and
   counted, never raised as errors.
2. **Deduplicate.** An integrity value already seen within the retention window
   (3600 s) is dropped, so retransmissions are harmless.
3. **Check key bounds and version.** See [encryption.md](encryption.md) and
   [connection_establishment.md](connection_establishment.md#version-negotiation).
4. **Align the sequence.** A version advert with a new epoch resets the inbound
   state first, see
   [Counterpart restart](connection_establishment.md#counterpart-restart).
5. **Bookkeeping.** The id is reported to message control (`idArrived`) for gap
   detection, and the message is stored.
6. **Route by type.** Service messages go to `ErmesService`; data messages go to
   the delivery queue; chunks go to reassembly.
7. **Reassemble (`ErmesChunkGroups`).** Chunks sharing a `refId` accumulate in a
   `ChunkHandler`, which validates each `index` against `roof`, enforces the
   optional size cap and ignores duplicates. Once all `roof` chunks are present
   they are joined in index order.
8. **Deliver.** `ObservableQueue` drains to the registered data listeners.

After each data message or chunk, the service runs the threshold checks
described in [retransmission.md](retransmission.md).

### Incomplete groups

- A **reconnect** keeps partially reassembled groups (§5, §7.3).
- A **`gone`** naming any member id discards the whole group: it can no longer
  be completed. Later chunks of that `refId` are ignored and its ids are no
  longer requested.
