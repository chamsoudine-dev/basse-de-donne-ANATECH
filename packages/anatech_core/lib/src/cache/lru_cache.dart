import 'dart:collection';

/// Bounded least-recently-used cache (L1, in memory).
///
/// The cache is never a source of truth: the engine invalidates entries on
/// every write and clears it entirely on rollback.
class LruCache<K, V> {
  LruCache(this.capacity) : assert(capacity >= 0);

  final int capacity;
  final LinkedHashMap<K, V> _map = LinkedHashMap();
  int hits = 0;
  int misses = 0;

  int get length => _map.length;

  V? get(K key) {
    final v = _map.remove(key);
    if (v == null) {
      misses++;
      return null;
    }
    _map[key] = v;
    hits++;
    return v;
  }

  void put(K key, V value) {
    if (capacity == 0) return;
    _map.remove(key);
    _map[key] = value;
    while (_map.length > capacity) {
      _map.remove(_map.keys.first);
    }
  }

  void remove(K key) => _map.remove(key);

  void removeWhere(bool Function(K key) test) =>
      _map.removeWhere((k, _) => test(k));

  void clear() => _map.clear();

  double get hitRate => hits + misses == 0 ? 0 : hits / (hits + misses);
}
