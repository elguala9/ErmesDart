# Message Types

Every wire unit is a `MessageRoot` envelope carrying one inner message. The inner
message is a JSON object `{type, message}`, where `type` is `data`, `chunk` or
`service` (§7.2).

## Envelope: `MessageRoot`

| Wire field | Presence | Purpose |
|---|---|---|
| `v` | always | envelope version, the string `"3.0"` |
| `integrityCheckValue` | always | SHA-256 of the serialized inner message, computed **before** encryption, lowercase hex |
| `message` | plaintext only | the inner message, inline |
| `messageSerialized` | encrypted only | the encrypted inner message, base64 |
| `digest` | encrypted only | id of the key used, lowercase hex |

An envelope carries either `message`, or `messageSerialized` together with
`digest`, never both forms (§7.1). A receiver discards an envelope that breaks
this rule, whose `v` is missing or malformed, whose major version it does not
support, or whose integrity value does not match.

Plaintext:

```json
{
  "v": "3.0",
  "message": {"type": "data", "message": {"id": 7, "data": "aGVsbG8="}},
  "integrityCheckValue": "<64 hex characters>"
}
```

Encrypted:

```json
{
  "v": "3.0",
  "messageSerialized": "<base64 ciphertext>",
  "integrityCheckValue": "<64 hex characters>",
  "digest": "<hex key id>"
}
```

## Type hierarchy

```mermaid
classDiagram
    class MessageRoot {
        +Map messageJson
        +Uint8List messageSerialized
        +Object integrityCheckValue
        +Digest digest
    }
    class InternalMessage {
        +MessageValue type
        +MessageType message
    }
    class MessageValue {
        <<enumeration>>
        base
        chunk
        service
    }

    MessageRoot --> InternalMessage : carries
    InternalMessage --> MessageValue : type
    InternalMessage --> MessageType : message

    class MessageType {
        <<union>>
    }
    class MessageData {
        +int id
        +Uint8List data
    }
    class ChunkMessage {
        +int id
        +Uint8List data
        +String refId
        +int index
        +int roof
    }
    class ServiceMessage {
        <<sealed>>
        +int id
    }
    MessageType <|-- MessageData : data
    MessageType <|-- ChunkMessage : chunk
    MessageType <|-- ServiceMessage : service

    ServiceMessage <|-- ServiceMessageVersion
    ServiceMessage <|-- ServiceMessageControl
    ServiceMessage <|-- ServiceMessageAcknowledge
    ServiceMessage <|-- ServiceMessageArrayRequest
    ServiceMessage <|-- ServiceMessageGone
    ServiceMessage <|-- ServiceMessageNewKey
    ServiceMessage <|-- ServiceMessageNewPubKey
    ServiceMessage <|-- ServiceMessageConnectionClose
```

`MessageValue.base` is the in-memory name of the wire type `data`. In memory
`messageJson` holds the wire field `message`, and `v` is added at serialization.

## Payloads

Every message of any type carries an `id` from one per-Connection sequence that
only grows and is never reused, not even after a reconnect (§5, §7.2).

### `MessageData` (`data`)
A complete, non-fragmented user message: `id` and `data` (base64 on the wire).

### `ChunkMessage` (`chunk`)
One fragment of a larger message. All chunks of the same logical message share a
`refId` (UUID v4); `index` is the 0-based position and `roof` the total count.
Each chunk has its own `id` and its own envelope. See
[message_lifecycle.md](message_lifecycle.md#fragmentation) for the sizes.

### Service messages (`service`)

| Type | `reason` | Carries | Role |
|---|---|---|---|
| `ServiceMessageVersion` | `v` | `version`, `ack`, `epoch`, `firstId` | version advert; the first message on a connection; also identifies the id sequence |
| `ServiceMessageControl` | `c` | — | generic control; triggers a missing-id check |
| `ServiceMessageAcknowledge` | `a` | `ackCurrentId`, `ackLastReceivedId` | reports progress; drives resend, gap detection and eviction |
| `ServiceMessageArrayRequest` | `array` | `arrayId` | asks for specific missing ids |
| `ServiceMessageGone` | `gone` | `arrayId` | ids that can no longer be resent |
| `ServiceMessageNewKey` | `newkey` | `algorithm`, `key`, `start`, `expiration`, `startMessage`, `endMessage` | rotates the session key; never used for the first key |
| `ServiceMessageNewPubKey` | `newpubkey` | `key` | announces a new ECDH public key |
| `ServiceMessageConnectionClose` | `x` | — | graceful teardown |

Either acknowledge field may be null: `ackCurrentId` before anything was sent,
`ackLastReceivedId` while id 0 is still missing (§9.2).

## Routing on receive

```mermaid
flowchart TB
    root["envelope bytes"] --> dec["decode, verify, deduplicate"]
    dec --> im["inner message"]
    im --> sw{"type"}
    sw -->|data| data["queue → onDataArrived"]
    sw -->|chunk| chunk["reassembly by refId<br>→ queue when complete"]
    sw -->|service| svc{"reason"}
    svc --> ver["v → version negotiation"]
    svc --> ack["a → record gap, evict, resend"]
    svc --> arr["array → sendAgain(ids), else gone"]
    svc --> gone["gone → drop refId groups,<br>stop requesting"]
    svc --> key["newkey → addDecryptCipher"]
    svc --> pub["newpubkey → re-derive keys"]
    svc --> ctl["c → missing-id check"]
    svc --> close["x → teardown"]
```

Cross-references: [message_lifecycle.md](message_lifecycle.md) (send/receive
pipeline), [connection_establishment.md](connection_establishment.md#version-negotiation)
(version advert), [encryption.md](encryption.md) (key messages),
[retransmission.md](retransmission.md) (acknowledge, array request, gone).
