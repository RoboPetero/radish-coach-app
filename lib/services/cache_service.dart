import 'package:get/get.dart';

class _CacheEntry<T> {
  final T data;
  final DateTime cachedAt;
  final Duration ttl;

  _CacheEntry({required this.data, required this.cachedAt, required this.ttl});

  bool get isExpired => DateTime.now().difference(cachedAt) > ttl;
}

class CacheService extends GetxService {
  static CacheService? _instance;
  static CacheService get instance => _instance ??= CacheService();

  CacheService() {
    _instance = this;
  }

  final Map<String, _CacheEntry> _cache = {};

  /// Default TTL values for different data types
  static const Duration userTTL = Duration(minutes: 5);
  static const Duration skuTTL = Duration(minutes: 30);
  static const Duration noticeTTL = Duration(hours: 24);
  static const Duration movementTTL = Duration(hours: 24);
  static const Duration configTTL = Duration(hours: 12);
  static const Duration orderTTL = Duration(minutes: 2);

  /// Get cached data, returns null if expired or not found
  T? get<T>(String key) {
    final entry = _cache[key];
    if (entry == null || entry.isExpired) {
      _cache.remove(key);
      return null;
    }
    return entry.data as T;
  }

  /// Store data with a TTL
  void set<T>(String key, T data, {Duration ttl = const Duration(minutes: 5)}) {
    _cache[key] = _CacheEntry(
      data: data,
      cachedAt: DateTime.now(),
      ttl: ttl,
    );
  }

  /// Invalidate a specific cache entry
  void invalidate(String key) {
    _cache.remove(key);
  }

  /// Invalidate all entries matching a prefix
  void invalidatePrefix(String prefix) {
    _cache.removeWhere((key, _) => key.startsWith(prefix));
  }

  /// Invalidate user-related caches (call after login, payment, profile update)
  void invalidateUser() {
    invalidatePrefix('user_');
  }

  /// Clear all cache
  void clearAll() {
    _cache.clear();
  }

  /// Helper: fetch with cache. Returns cached data or calls [fetcher] and caches the result.
  Future<T> getOrFetch<T>(
    String key, {
    required Future<T> Function() fetcher,
    required Duration ttl,
  }) async {
    final cached = get<T>(key);
    if (cached != null) return cached;

    final data = await fetcher();
    set(key, data, ttl: ttl);
    return data;
  }
}
