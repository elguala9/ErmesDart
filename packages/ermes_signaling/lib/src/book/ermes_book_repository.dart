import 'package:iermes/iermes.dart';
import 'package:singleton_manager/singleton_manager.dart';
import 'package:stun_shsp/stun_shsp.dart';

import '../support/exceptions.dart';
import 'book_data.dart';

export 'book_data.dart';

/// ErmesBookRepository - contact management.
/// Ported from: ErmesBookRepository.ts
///
/// Responsibilities:
/// - CRUD operations on contacts
/// - Cursor-based pagination
/// - Filesystem-safe ID sanitisation
@dependencyInjectable
class ErmesBookRepository implements IErmesBookRepository<BookData> {
  /// Creates an empty in-memory contact book repository.
  ErmesBookRepository();

  factory ErmesBookRepository.dependencyInjectionFactory({
    // ignore: avoid_unused_constructor_parameters
    String key = 'default',
    // ignore: avoid_unused_constructor_parameters
    String subkey = 'default',
    // ignore: prefer_expression_function_bodies
  }) {
    // GENERATED CODE - DO NOT MODIFY BY HAND
    return ErmesBookRepository(); // GENERATED CODE - DO NOT MODIFY BY HAND
  } // GENERATED CODE - DO NOT MODIFY BY HAND

  /// In-memory store mapping peer IDs to their book entries.
  final Map<IdPeer, BookData> _books = {};

  /// In-memory store mapping peer IDs to their full peer information.
  final Map<IdPeer, ErmesPeerInfo> _peerInfos = {};

  /// Stores a contact account, persisting peer info and book data when present.
  @override
  void setAccount(AccountInfo<BookData> info) {
    if (info.peerInfo != null) {
      _peerInfos[info.account] = info.peerInfo!;
    }
    if (info.info != null) {
      _books[info.account] = BookData(
        peerId: info.account,
        name: info.info!.name,
        timestamp: DateTime.now().millisecondsSinceEpoch,
      );
    }
  }

  /// Updates an existing contact account; throws if the account is unknown.
  @override
  void updateAccount(AccountInfo<BookData> info) {
    final existing = _books[info.account];
    if (existing == null) {
      throw SignalingException('Account not found: ${info.account}');
    }
    _books[info.account] = BookData(
      peerId: info.account,
      name: info.info?.name ?? existing.name,
      timestamp: DateTime.now().millisecondsSinceEpoch,
    );
  }

  /// Retrieves a stored contact account; throws if it does not exist.
  @override
  AccountInfo<BookData> getAccount(String account) {
    final book = _books[account];
    if (book == null) {
      throw SignalingException('Account not found: $account');
    }
    return AccountInfo(account: account, info: book);
  }

  /// Returns a paginated slice of stored accounts starting from the cursor.
  @override
  PaginationDto<AccountInfo<BookData>, String> getAccountList(
    String cursor,
    int limit,
  ) {
    final sortedIds = _books.keys.toList()..sort();
    final startIndex = cursor.isEmpty
        ? 0
        : sortedIds.indexWhere((id) => id == cursor);
    final validStartIndex = startIndex >= 0 ? startIndex : 0;
    final items = <AccountInfo<BookData>>[];
    for (final id
        in sortedIds.skip(validStartIndex).take(limit > 0 ? limit : 0)) {
      items.add(AccountInfo<BookData>(account: id, info: _books[id]));
    }
    final hasMore = validStartIndex + limit < sortedIds.length;

    return PaginationDto<AccountInfo<BookData>, String>(
      cursor: cursor,
      pageSize: limit,
      totalItems: sortedIds.length,
      eof: !hasMore,
      items: items,
      nextCursor: hasMore && items.isNotEmpty
          ? '${items.last.account}_next'
          : '',
    );
  }

  /// Removes the given account and reports whether it existed.
  @override
  bool deleteAccount(String account) => _books.remove(account) != null;

  /// Clears all stored data.
  @override
  void destroy() => clear();

  /// Clears all stored data.
  @override
  void clear() {
    _books.clear();
    _peerInfos.clear();
  }

  /// Returns the number of stored book entries.
  @override
  int numberOfElements() => _books.length;

  /// Returns the list of all stored peer IDs.
  @override
  List<String> listOfIds() => _books.keys.cast<String>().toList();

  /// Returns the stored peer info for the account, or null if absent.
  @override
  ErmesPeerInfo? getPeerInfo(IdAccountType account) => _peerInfos[account];
}
