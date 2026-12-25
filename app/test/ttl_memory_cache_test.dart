import 'package:flutter_test/flutter_test.dart';
import 'package:trusttag_app/core/cache/ttl_memory_cache.dart';

void main() {
  group('AppCacheKeys', () {
    test('normalises casing and whitespace for policy answer cache keys', () {
      final k1 = AppCacheKeys.policyAnswerKey(
        policyId: 'polWM',
        policyVersion: 1,
        question: '  Is Water   Damage covered? ',
      );
      final k2 = AppCacheKeys.policyAnswerKey(
        policyId: 'polWM',
        policyVersion: 1,
        question: 'is water damage covered?',
      );

      expect(k1, k2);
      expect(k1, startsWith('tt:ai:qa:polWM:v1:'));
    });
  });

  group('TtlMemoryCache', () {
    test('returns hit before TTL expiry and null at/after expiry', () {
      var now = DateTime.utc(2026, 12, 25, 10, 0, 0);
      final cache = TtlMemoryCache<String, String>(clock: () => now);

      cache.set('k1', 'value-1', const Duration(minutes: 5));
      expect(cache.get('k1'), 'value-1');
      expect(cache.hitCount, 1);

      now = now.add(const Duration(minutes: 4, seconds: 59));
      expect(cache.get('k1'), 'value-1');

      now = now.add(const Duration(seconds: 1));
      expect(cache.get('k1'), isNull);
      expect(cache.missCount, 1);
    });

    test('evicts least-recently-used entry when maxEntries is exceeded', () {
      final cache = TtlMemoryCache<String, int>(
        maxEntries: 2,
        clock: () => DateTime.utc(2026, 12, 25),
      );

      cache.set('a', 1, const Duration(hours: 1));
      cache.set('b', 2, const Duration(hours: 1));
      // Touch 'a' so 'b' becomes least-recently-used.
      expect(cache.get('a'), 1);
      cache.set('c', 3, const Duration(hours: 1));

      expect(cache.get('b'), isNull);
      expect(cache.get('a'), 1);
      expect(cache.get('c'), 3);
    });

    test('getOrLoad runs loader once on miss and serves cached result on hit', () {
      var calls = 0;
      final cache = TtlMemoryCache<String, String>(
        clock: () => DateTime.utc(2026, 12, 25),
      );

      final first = cache.getOrLoad(
        'q1',
        const Duration(hours: 24),
        () {
          calls += 1;
          return 'Clause 2.1 excludes water damage.';
        },
      );
      final second = cache.getOrLoad(
        'q1',
        const Duration(hours: 24),
        () {
          calls += 1;
          return 'Should not execute';
        },
      );

      expect(first, second);
      expect(calls, 1);
      expect(cache.hitCount, 1);
      expect(cache.missCount, 1);
    });

    test('invalidates matching entries cleanly', () {
      final cache = TtlMemoryCache<String, String>(
        clock: () => DateTime.utc(2026, 12, 25),
      );
      cache.set('tt:ai:qa:polWM:1', 'a', const Duration(hours: 1));
      cache.set('tt:ai:qa:polTV:1', 'b', const Duration(hours: 1));

      cache.invalidateWhere((k) => k.contains('polWM'));
      expect(cache.get('tt:ai:qa:polWM:1'), isNull);
      expect(cache.get('tt:ai:qa:polTV:1'), 'b');

      cache.invalidate('tt:ai:qa:polTV:1');
      expect(cache.length, 0);
    });
  });
}
