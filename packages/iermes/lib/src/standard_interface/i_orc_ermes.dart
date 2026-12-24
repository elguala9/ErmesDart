import 'i_orc_ermes_book.dart';
import 'i_orc_ermes_connections.dart';
import 'i_orc_ermes_signaling.dart';

/// Orchestrator interface for managing multiple Ermes connections
///
/// This high-level facade composes three role interfaces:
/// - [IOrcErmesConnections]: connection orchestration and message routing
/// - [IOrcErmesBook]: account book operations, so that callers never need to
///   interact with the internal [IErmesBookService] directly
/// - [IOrcErmesSignaling]: signaling server operations
///
/// Consumers that only need one role can depend on that role interface.
///
/// [TBookInfo] The type used for account metadata in the book service.
abstract class IOrcErmes<TBookInfo>
    implements
        IOrcErmesConnections,
        IOrcErmesBook<TBookInfo>,
        IOrcErmesSignaling {}
