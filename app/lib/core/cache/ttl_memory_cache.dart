import 'dart:collection';

/// Default TTL durations for client-side read caching.
/// Never cache secrets, raw phone numbers, or invoice files in memory.
class AppCacheTtl {
  const AppCacheTtl._();

  static const Duration policyAnswer = Duration(hours: 24);
  static const Duration policyTerms = Duration(hours: 1);
  static const Duration filteredList = Duration(minutes: 5);
}

/// Deterministic key helpers shared with the backend Redis key layout.
class AppCacheKeys {
  const AppCacheKeys._();

  static String normaliseQuestion(String question) {
    return question.trim().toLowerCase().replaceAll(RegExp(r'\s+'), ' ');
  }

  static String policyAnswerKey({
    required String policyId,
    required int policyVersion,
    required String question,
  }) {
    final norm = normaliseQuestion(question);
    return 'tt:ai:qa:$policyId:v$policyVersion:$norm';
  }
}

class _CacheEntry<V> {
  _CacheEntry({required this.value, required this.expiresAt});

  final V value;
  final DateTime expiresAt;
}

/// Lightweight LRU + TTL in-memory cache for fast UI reads in Flutter.
/// Uses an injectable clock so tests stay deterministic.
class TtlMemoryCache<K, V> {
  TtlMemoryCache({
    this.maxEntries = 100,
    DateTime Function()? clock,
  })  : assert(maxEntries > 0, 'maxEntries must be positive'),
        _clock = clock ?? DateTime.now;

  final int maxEntries;
  final DateTime Function() _clock;
  final LinkedHashMap<K, _CacheEntry<V>> _entries = LinkedHashMap();

  int _hits = 0;
  int _misses = 0;

  int get hitCount => _hits;
  int get missCount => _misses;
  int get length => _entries.length;

  V? get(K key) {
    final entry = _entries.remove(key);
    if (entry == null) {
      _misses += 1;
      return null;
    }
    if (!_clock().isBefore(entry.expiresAt)) {
      _misses += 1;
      return null;
    }
    // Move to most-recently-used position.
    _entries[key] = entry;
    _hits += 1;
    return entry.value;
  }

  void set(K key, V value, Duration ttl) {
    if (ttl <= Duration.zero) return;
    _entries.remove(key);
    while (_entries.length >= maxEntries) {
      _entries.remove(_entries.keys.first);
    }
    _entries[key] = _CacheEntry(
      value: value,
      expiresAt: _clock().add(ttl),
    );
  }

  V getOrLoad(K key, Duration ttl, V Function() loader) {
    final cached = get(key);
    if (cached != null) return cached;
    final fresh = loader();
    set(key, fresh, ttl);
    return fresh;
  }

  void invalidate(K key) {
    _entries.remove(key);
  }

  void invalidateWhere(bool Function(K key) predicate) {
    _entries.removeWhere((key, _) => predicate(key));
  }

  void clear() {
    _entries.clear();
    _hits = 0;
    _misses = 0;
  }
}
