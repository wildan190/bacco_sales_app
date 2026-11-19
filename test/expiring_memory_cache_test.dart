import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:bacco_sales_app/services/expiring_memory_cache.dart';

void main() {
  group('ExpiringMemoryCache', () {
    test('reuses cached values and deduplicates concurrent loads', () async {
      final cache = ExpiringMemoryCache<int>(ttl: const Duration(minutes: 1));
      final response = Completer<int>();
      var loadCount = 0;

      Future<int> load() {
        loadCount++;
        return response.future;
      }

      final first = cache.getOrLoad('items', load: load);
      final second = cache.getOrLoad('items', load: load);
      expect(loadCount, 1);

      response.complete(42);
      expect(await Future.wait([first, second]), [42, 42]);
      expect(await cache.getOrLoad('items', load: () async => ++loadCount), 42);
      expect(loadCount, 1);
    });

    test('force refresh reloads and replaces the cached value', () async {
      final cache = ExpiringMemoryCache<int>(ttl: const Duration(minutes: 1));
      var loadCount = 0;
      Future<int> load() async => ++loadCount;

      expect(await cache.getOrLoad('items', load: load), 1);
      expect(await cache.getOrLoad('items', load: load, forceRefresh: true), 2);
      expect(await cache.getOrLoad('items', load: load), 2);
      expect(loadCount, 2);
    });

    test(
      'clear prevents an older in-flight response from repopulating cache',
      () async {
        final cache = ExpiringMemoryCache<int>(ttl: const Duration(minutes: 1));
        final staleResponse = Completer<int>();
        final staleRequest = cache.getOrLoad(
          'items',
          load: () => staleResponse.future,
        );

        cache.clear();
        expect(await cache.getOrLoad('items', load: () async => 2), 2);
        staleResponse.complete(1);
        expect(await staleRequest, 1);
        expect(await cache.getOrLoad('items', load: () async => 3), 2);
      },
    );

    test(
      'expires entries and evicts old entries when capacity is reached',
      () async {
        final cache = ExpiringMemoryCache<int>(
          ttl: const Duration(milliseconds: 1),
          maxEntries: 1,
        );
        var loadCount = 0;
        Future<int> load() async => ++loadCount;

        expect(await cache.getOrLoad('first', load: load), 1);
        expect(await cache.getOrLoad('second', load: load), 2);
        expect(await cache.getOrLoad('first', load: load), 3);
        await Future<void>.delayed(const Duration(milliseconds: 5));
        expect(await cache.getOrLoad('first', load: load), 4);
      },
    );
  });
}
