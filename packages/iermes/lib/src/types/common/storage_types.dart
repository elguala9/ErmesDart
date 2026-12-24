/// Class that represents the requirement for a type to be stored
library;

import '../../../iermes.dart';

/// Deserialisation is not part of this contract: Dart does not inherit
/// factories or statics, so each implementation supplies its own decoder
/// (for example through `ErmesStorageRepository`'s `fromJsonFactory`).
abstract interface class StorageType {
  IdType get id;
  Map<String, dynamic> toJson();
  Map<String, dynamic> get json => toJson();
}
