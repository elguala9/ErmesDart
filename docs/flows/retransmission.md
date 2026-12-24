# Reliability & Retransmission

The transport is UDP, so the protocol layers reliability on top: each sent
envelope is kept for a bounded time, each received id is tracked, and gaps
trigger recovery (§9, §10). `MissingMessagesController` drives recovery;
`IErmesMessageControlService` tracks which ids have arrived.

## Two id sequences

Each peer numbers its own messages, so there are two separate sequences:

- **Inbound ids** belong to the counterpart. If one is missing, only the
  counterpart can resend it, so we must **ask**.
- **Outbound ids** are ours. If the counterpart is missing one, we **resend**.

Our own missing-id record never leads us to resend our own messages.

## Id tracking

```mermaid
flowchart LR
    rx["message received"] --> arr["idArrived(id)"]
    ackc["acknowledge received"] --> cur["counterpartCurrentId(ackCurrentId)"]
    arr --> rec["missing-id record"]
    cur --> rec
    rec --> last["getLastReceivedId()<br>= highest contiguous id"]
    rec --> miss["idsToRequest()<br>numberOfMissingIds()"]
```

A gap normally shows when a higher id arrives. If the **last** messages are
lost, nothing arrives afterwards to reveal it; `ackCurrentId`, the
counterpart's highest sent id, covers that case (§9.2).

When the counterpart starts a new sequence, `startFrom(firstId)` clears the
record; see
[Counterpart restart](connection_establishment.md#counterpart-restart).

## The four recovery paths

```mermaid
flowchart TB
    subgraph ask["We are missing inbound ids"]
        p1["1. Periodic check<br>every 1 s"] --> req["idsToRequest()"]
        p2["2. Threshold<br>after each data message:<br>10 or more missing"] --> req
        req --> sar["send array request (arrayId)"]
    end

    subgraph resend["The counterpart is missing our ids"]
        p3["3. Acknowledge received<br>ackLastReceivedId = X"] --> gap["gap = our highest sent id − X"]
        gap -->|"gap > 0, no progress<br>since the previous ack"| smm["sendMissingMessages(ids)"]
        p4["4. Array request received"] --> smm
        smm --> have{"still held?"}
        have -->|yes| again["sendAgain(id)<br>original bytes"]
        have -->|no| gone["send gone (arrayId)"]
    end
```

| # | Path | Trigger | Action |
|---|---|---|---|
| 1 | Periodic check | timer, 1 s on the `OrcErmes` path | send an array request |
| 2 | Threshold | 10 missing ids (fixed for 3.0, §7.5) | send an array request |
| 3 | Acknowledge | counterpart's `ServiceMessageAcknowledge` | resend the implied gap |
| 4 | Array request | counterpart's `ServiceMessageArrayRequest` | resend the listed ids |

Limits applied by this implementation:

- Array requests are at least 500 ms apart and are not sent while the link is
  down. Each names at most 100 ids; longer lists are split.
- On an acknowledge, a resend starts only when two in a row report the same
  `ackLastReceivedId`, since later ids may still be in flight. At most 100 ids
  are resent per acknowledge.

## Sending acknowledges

`AcknowledgeScheduler` sends an acknowledge every 10 received data messages, and
on the periodic timer when something was sent or received since the previous
one. An idle link therefore carries no acknowledges.

## Example

```mermaid
sequenceDiagram
    participant A as Peer A (sender)
    participant B as Peer B (receiver)

    A->>B: messages id 0..10
    Note over B: ids 4 and 7 lost in transit
    B->>A: acknowledge(ackLastReceivedId=3)
    Note over A: evict ids 0..3
    Note over B: periodic check: missing 4 and 7
    B->>A: array request([4, 7])
    Note over A: 4 still held, 7 no longer held
    A->>B: sendAgain(4), original bytes
    A->>B: gone([7])
    Note over B: stop requesting 7
```

## Eviction and `gone`

A sent envelope leaves the retransmission mapping (§10.2) when:

- the counterpart acknowledges it, that is `id <= ackLastReceivedId`; or
- it is older than **3600 s**, even if it was never acknowledged. This is
  checked on access and by a sweep every 60 s.

A request for an id no longer held is never ignored: the answer is `gone`. On
receiving `gone`, a peer stops requesting those ids and discards every `refId`
group that contains one of them (§7.3). A `gone` is not itself answered.

## Why retransmission is safe

- **Same bytes:** `sendAgain(id)` sends the stored envelope unchanged, with the
  same encryption and digest (§9.5).
- **Deduplication:** the receiver drops an integrity value it has already
  processed.
- **Per-fragment recovery:** each chunk has its own id, so only the missing
  chunks are requested.
- **Continuity:** ids, gap tracking and held envelopes survive a reconnect, so
  messages lost during an outage can still be recovered (§5).

See [message_lifecycle.md](message_lifecycle.md) for the full send/receive
pipeline these hooks plug into.
