# ErmesDart Flow Documentation

End-to-end documentation of the ErmesDart peer-to-peer protocol: how peers
discover each other, establish a transport, optionally encrypt it, and exchange
reliable, fragmented messages.

These documents describe how this implementation realizes protocol version
**3.0**. The normative source is the
[ERMES Protocol Specification](../rfc/ermes-protocol.md), together with its
[Nostr signaling companion](../rfc/ermes-signaling-nostr.md). A `§` reference
points to a section of the protocol specification. If a flow and the
specification disagree, the specification wins and the flow must be fixed.

## Suggested reading order

| Document | Covers | RFC |
|---|---|---|
| [architecture.md](architecture.md) | Package layout, runtime component map, layered responsibilities | §2, §4 |
| [connection_establishment.md](connection_establishment.md) | `openConnection()`: publish/poll signals → dial every family → version negotiation → reconnect | §5, §7.1 |
| [signaling_handshake.md](signaling_handshake.md) | Signal creation, contents, validation and republishing | §6 |
| [encryption.md](encryption.md) | ECDH-derived first key, session-key and public-key rotation, per-message encrypt/decrypt | §7.4, §8 |
| [message_lifecycle.md](message_lifecycle.md) | Send pipeline and receive pipeline | §7 |
| [message_types.md](message_types.md) | The envelope and every payload / service-message type | §7.1, §7.2 |
| [retransmission.md](retransmission.md) | Id tracking, the four recovery paths, `gone`, eviction | §9, §10 |

The diagrams are written in [Mermaid](https://mermaid.js.org/) and render
directly on GitHub.
