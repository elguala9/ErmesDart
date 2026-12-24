import '../../iermes.dart';

/// Account book role of the orchestrator.
///
/// Mirrors [IErmesBookService] so that callers never need to reach the book
/// service directly. These methods are async on purpose: the orchestrator
/// returns a [Future] so that the book can be swapped for an implementation
/// that is backed by asynchronous storage without changing callers.
///
/// [TBookInfo] The type used for account metadata in the book service.
abstract class IOrcErmesBook<TBookInfo> {
  /// Set an account in the book
  ///
  /// [info] Info on the account
  Future<void> setAccount(AccountInfo<TBookInfo> info);

  /// Update an account in the book
  ///
  /// [info] Account information to update
  Future<void> updateAccount(AccountInfo<TBookInfo> info);

  /// Get account information from the book
  ///
  /// [account] The account identifier to retrieve
  /// Returns the account information stored in the book
  /// Throws if account not found
  Future<AccountInfo<TBookInfo>> getAccount(IdAccountType account);

  /// Get a paginated list of accounts
  ///
  /// [cursor] The account ID from which to start retrieval
  /// (alphabetically ordered)
  /// [limit] Maximum number of accounts to return
  /// Returns a paginated list of account information
  Future<PaginationDto<AccountInfo<TBookInfo>, IdAccountType>> getAccountList(
    IdAccountType cursor,
    int limit,
  );

  /// Delete an account from the book
  ///
  /// [account] The account identifier to delete
  /// Returns true if the account was deleted, false if it didn't exist
  Future<bool> deleteAccount(IdAccountType account);

  /// Clear all accounts from the book
  Future<void> clear();

  /// Get the number of accounts in the book
  ///
  /// Returns the count of stored accounts
  Future<int> numberOfElements();

  /// Get a list of all account IDs
  ///
  /// Returns a list of all stored account identifiers
  Future<List<IdAccountType>> listOfIds();

  /// Get peer information for an account
  ///
  /// [account] The account identifier to retrieve peer info for
  /// Returns the peer information if available, null otherwise
  Future<ErmesPeerInfo?> getPeerInfo(IdAccountType account);
}
