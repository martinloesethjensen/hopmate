class SearchCache {
  SearchCache._();
  static final instance = SearchCache._();

  final _cache = <String, _CacheEntry>{};
  static const _ttl = Duration(minutes: 5);

  List<Map<String, dynamic>>? get(String key) {
    final entry = _cache[key];
    if (entry == null) return null;
    if (DateTime.now().difference(entry.timestamp) > _ttl) {
      _cache.remove(key);
      return null;
    }
    return entry.results;
  }

  void set(String key, List<Map<String, dynamic>> results) {
    _cache[key] = _CacheEntry(results, DateTime.now());
  }
}

class _CacheEntry {
  _CacheEntry(this.results, this.timestamp);
  final List<Map<String, dynamic>> results;
  final DateTime timestamp;
}
