# Encryption & Key Exchange

Encryption is optional in the protocol (§8.5) and enabled by default in
`OrcErmes`. Without a session key messages travel in the clear, still protected
by the integrity value. With one, the **entire inner message** is encrypted,
including ids and service-message fields (§8.4).

- **Key agreement:** `ECDHKeyExchangeService` (P-256).
- **First session keys:** `OrcSignalCipherApplier`, `deriveDirectionalCiphers`.
- **Per-Connection ciphers:** `ErmesPeerCipher` (via `ErmesPeerCipherHandler`,
  keyed by peer and address family).
- **Session-key rotation:** `ErmesPeerKeyRotator`, `ServiceMessageNewKey`.
- **Public-key rotation:** `ErmesPubKeyRotator`, `ServiceMessageNewPubKey`.

## First session keys

The first keys are **never transmitted**. Only public keys are exchanged, inside
the signals; each peer then derives the same keys on its own (§6.3, §8.1).

```mermaid
sequenceDiagram
    participant A as Peer A
    participant SS as Signaling channel
    participant B as Peer B

    A->>SS: signal with A's public key
    B->>SS: signal with B's public key
    SS-->>A: B's public key
    SS-->>B: A's public key
    Note over A: ECDH(A private, B public) → shared secret
    Note over B: ECDH(B private, A public) → same shared secret
    Note over A,B: HKDF-SHA256(secret, salt, family + direction)
    Note over A,B: key A→B: A encrypts, B decrypts<br>key B→A: B encrypts, A decrypts
```

- **Directional:** each direction has its own key (§8.2).
- **Per family:** the address family is part of the derivation context, so the
  IPv4 and IPv6 Connections to the same peer never share a key.
- **Salt:** SHA-256 of the two public keys, sorted so that both sides agree.

## Session-key rotation

A peer replaces its outbound key every **1000 sent envelopes** (§7.5, §8.3).
Data messages, each fragment and service messages all count. Received messages
and retransmissions do not. There is no time-based rotation of session keys.

```mermaid
sequenceDiagram
    participant A as Peer A (sender)
    participant B as Peer B (receiver)

    Note over A: 1000 envelopes sent under key K1
    A->>A: generate random AES key K2
    A->>B: newkey(K2, startMessage), encrypted under K1
    B->>B: addDecryptCipher(K2), K1 kept
    A->>A: make K2 the current outbound key, drop K1
    A->>B: following messages, encrypted under K2
```

The order matters (§7.4): `newkey` is encrypted under the **previous** key, and
only after it has been dispatched does the current-key pointer move. A new key
is therefore never exposed in the clear.

## Public-key rotation

`ErmesPubKeyRotator` replaces the local ECDH key pair every **86400 s** (1 day,
§8.6). `IdSignaling` does not change.

```mermaid
sequenceDiagram
    participant A as Peer A
    participant SS as Signaling channel
    participant B as Peer B

    A->>A: generate a new P-256 key pair
    A->>B: newpubkey(new public key), on every Connection
    B->>B: re-derive the directional keys
    A->>A: re-derive the directional keys
    A->>SS: republish the signal (same IdSignaling, new key)
```

If the in-band `newpubkey` is lost, the counterpart still finds the new key in
the republished signal: `OrcRepublishedKeyWatcher` checks the signals of
connected peers every 60 s. Session-key rotation then continues on the new keys.

## Holding and selecting keys

| | Outbound | Inbound |
|---|---|---|
| Selection | one explicit "current key" pointer | by the envelope's `digest` |
| Keys held | the current one, plus the next during a switch | up to 16, oldest evicted first |
| Wall-clock expiry | expired keys are no longer used | never evicts or rejects a key |
| Id bounds | — | message `id` must be within `[startMessage, endMessage]` |

Keeping earlier decrypt keys is the grace period for messages already in flight.
`start` and `expiration` are only advisory for the receiver, because the two
clocks need not be synchronized. The id bounds are enforced instead: a message
outside them is dropped like any other integrity failure (§7.4).

## Per-message encrypt / decrypt

```mermaid
flowchart TB
    subgraph out["Outbound (buildMessageRoot)"]
        o1["serialize {type, message}"] --> o2["SHA-256 of the plaintext<br>→ integrityCheckValue"]
        o2 --> o3{"current outbound<br>key?"}
        o3 -->|yes| o4["encrypt → messageSerialized<br>+ digest"]
        o3 -->|no| o5["message (in the clear)"]
    end

    subgraph in["Inbound (decodeMessageEnvelope)"]
        i1["parse envelope"] --> i2{"digest<br>present?"}
        i2 -->|yes| i3["find the decrypt key by digest<br>→ decrypt"]
        i2 -->|no| i4["read message"]
        i3 --> i5["recompute SHA-256<br>and compare"]
        i4 --> i5
        i5 --> i6["check the key's id bounds"]
    end
```

`digest` is the key id: it depends only on the key material, so it is the same
for every message sent under that key (§7.1). A frame that names an unknown key
or fails to decrypt is **dropped**, not raised as an error, since any stray
datagram can reach a UDP socket.

## `ServiceMessageNewKey` fields

| Field | Meaning |
|---|---|
| `algorithm` | symmetric cipher the key is for (AES in the rotation flow) |
| `key` | the key material |
| `start` / `expiration` | advisory validity window; not enforced by the receiver |
| `startMessage` | first id encrypted under the key (id of the `newkey` + 1); enforced |
| `endMessage` | last id under the key, when known; enforced when present |
