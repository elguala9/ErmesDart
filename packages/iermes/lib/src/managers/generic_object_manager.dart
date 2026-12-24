/// Generic key-value manager with singleton support per-type.
library;

class GenericObjectManager<K, V> {

  /// Protected constructor per permettere sottoclassi di estendere
  GenericObjectManager();

  /// Private constructor per il singleton generico
  GenericObjectManager._internal();
  static final Map<String, Object> _instances = {};

  final Map<K, V> _objects = {};

  /// Ottiene l'istanza singleton per la coppia di tipi K, V
  /// Usa una chiave basata sui tipi per distinguere diverse combinazioni
  static GenericObjectManager<K, V> instance<K, V>() {
    final key = '${K}_$V';
    final existing = _instances[key];
    if (existing is GenericObjectManager<K, V>) {
      return existing;
    }
    final created = GenericObjectManager<K, V>._internal();
    _instances[key] = created;
    return created;
  }

  /// Aggiunge o aggiorna un oggetto con la chiave fornita
  void set(K key, V value) {
    _objects[key] = value;
  }

  /// Recupera un oggetto dalla chiave
  V? get(K key) => _objects[key];

  /// Rimuove un oggetto dalla chiave
  V? remove(K key) => _objects.remove(key);

  /// Verifica se una chiave esiste
  bool contains(K key) => _objects.containsKey(key);

  /// Ottiene tutte le chiavi
  Iterable<K> get keys => _objects.keys;

  /// Ottiene tutti i valori
  Iterable<V> get values => _objects.values;

  /// Pulisce tutti gli oggetti
  void clear() {
    _objects.clear();
  }

  /// Numero di oggetti gestiti
  int get length => _objects.length;
}
