import 'dart:collection';

class _CacheEntry<T> {
  final T value;
  final DateTime expiresAt;

  const _CacheEntry(this.value, this.expiresAt);
}

class ExpiringMemoryCache<T> {
  ExpiringMemoryCache({
    required this.ttl,
    this.maxEntries = 24,
  }) : assert(maxEntries > 0);

  final Duration ttl;
  final int maxEntries;
  final LinkedHashMap<String, _CacheEntry<T>> _entries = LinkedHashMap();
  final Map<String, Future<T>> _inFlight = {};
  int _generation = 0;

  Future<T> getOrLoad(
    String key, {
    required Future<T> Function() load,
    bool forceRefresh = false,
    bool Function(T value)? shouldCache,
  }) {
    if (forceRefresh) {
      _entries.remove(key);
      _inFlight.remove(key);
    } else {
      final cached = _entries.remove(key);
      if (cached != null) {
        if (cached.expiresAt.isAfter(DateTime.now())) {
          _entries[key] = cached;
          return Future.value(cached.value);
        }
      }

      final pending = _inFlight[key];
      if (pending != null) return pending;
    }

    final requestGeneration = _generation;
    late final Future<T> request;
    request = Future<T>.sync(load)
        .then((value) {
          if (requestGeneration == _generation &&
              ttl > Duration.zero &&
              (shouldCache?.call(value) ?? true)) {
            _entries.remove(key);
            _entries[key] = _CacheEntry(
              value,
              DateTime.now().add(ttl),
            );
            while (_entries.length > maxEntries) {
              _entries.remove(_entries.keys.first);
            }
          }
          return value;
        })
        .whenComplete(() {
          if (identical(_inFlight[key], request)) {
            _inFlight.remove(key);
          }
        });
    _inFlight[key] = request;
    return request;
  }

  void clear() {
    _generation++;
    _entries.clear();
    _inFlight.clear();
  }
}
