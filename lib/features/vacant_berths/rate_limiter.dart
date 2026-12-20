/// Keeps the chart feature inside the limits the owner set: 30 requests a
/// minute, a small gap between calls, one retry, and a short cache.
class ChartRateLimiter {
  ChartRateLimiter({
    this.maxPerMinute = 30,
    this.minGap = const Duration(seconds: 1),
    this.cacheFor = const Duration(minutes: 10),
    this.maxRetries = 1,
    DateTime Function()? clock,
  }) : _clock = clock ?? DateTime.now;

  final int maxPerMinute;
  final Duration minGap;
  final Duration cacheFor;
  final int maxRetries;
  final DateTime Function() _clock;

  final List<DateTime> _calls = <DateTime>[];
  final Map<String, _CacheEntry> _cache = <String, _CacheEntry>{};
  DateTime? _lastCall;

  /// Cached answer for this train and date, if it is still fresh.
  T? cached<T>(String key) {
    final _CacheEntry? entry = _cache[key];
    if (entry == null) {
      return null;
    }
    if (_clock().difference(entry.storedAt) > cacheFor) {
      _cache.remove(key);
      return null;
    }
    return entry.value as T?;
  }

  void store(String key, Object value) {
    _cache[key] = _CacheEntry(value, _clock());
  }

  /// How long to wait before the next call, or null when it may go now.
  Duration? waitFor() {
    final DateTime now = _clock();
    _calls.removeWhere(
      (DateTime at) => now.difference(at) > const Duration(minutes: 1),
    );
    if (_calls.length >= maxPerMinute) {
      final DateTime oldest = _calls.first;
      final Duration wait = const Duration(minutes: 1) - now.difference(oldest);
      return wait.isNegative ? Duration.zero : wait;
    }
    if (_lastCall != null) {
      final Duration since = now.difference(_lastCall!);
      if (since < minGap) {
        return minGap - since;
      }
    }
    return null;
  }

  /// Records a call. Call this only when a request is actually sent.
  void recordCall() {
    final DateTime now = _clock();
    _calls.add(now);
    _lastCall = now;
  }

  /// The retry policy in one place: at most [maxRetries] attempts after a
  /// failure, and never a third.
  bool mayRetry(int attemptsSoFar) => attemptsSoFar <= maxRetries;

  int get callsInLastMinute => _calls.length;
}

class _CacheEntry {
  const _CacheEntry(this.value, this.storedAt);

  final Object value;
  final DateTime storedAt;
}
