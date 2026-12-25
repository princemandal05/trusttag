import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:trusttag_app/core/theme/app_theme.dart';
import 'package:trusttag_app/core/utils/pagination.dart';
import 'package:trusttag_app/data/mock/mock_state.dart';
import 'package:trusttag_app/features/wallet/presentation/wallet_home_screen.dart';

void main() {
  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  group('paginateItems', () {
    test('traverses all pages without duplicates or missing records', () {
      final source = ['w1', 'w2', 'w3', 'w4', 'w5'];
      final collected = <String>[];
      String? cursor;
      var pages = 0;

      do {
        final page = paginateItems<String>(
          source,
          cursorOf: (s) => s,
          limit: 2,
          cursor: cursor,
        );
        collected.addAll(page.items);
        cursor = page.nextCursor;
        pages += 1;
        expect(page.hasMore, cursor != null);
      } while (cursor != null);

      expect(pages, 3);
      expect(collected, source);
    });

    test('handles exact boundary and empty input cleanly', () {
      final exact = paginateItems<String>(
        ['a', 'b'],
        cursorOf: (s) => s,
        limit: 2,
      );
      expect(exact.hasMore, isFalse);
      expect(exact.nextCursor, isNull);

      final empty = paginateItems<String>(
        const [],
        cursorOf: (s) => s,
        limit: 6,
      );
      expect(empty.items, isEmpty);
      expect(empty.hasMore, isFalse);
    });
  });

  group('WalletHomeScreen pagination', () {
    testWidgets('shows Load more button when results exceed page size',
        (tester) async {
      tester.view.physicalSize = const Size(1280, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final container = ProviderContainer();
      addTearDown(container.dispose);
      final notifier = container.read(mockAppProvider.notifier);

      // Start with 4 mock warranties; add 4 more -> 8 total (> page size 6).
      for (var i = 1; i <= 4; i++) {
        notifier.addCustomerWarranty(
          brand: 'Brand$i',
          model: 'Model $i',
          category: 'laptop',
          serialNumber: 'LP-90000$i',
          purchaseOn: '2026-12-01',
          warrantyMonths: 12,
        );
      }

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp(
            theme: AppTheme.light(),
            home: const Scaffold(body: WalletHomeScreen()),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('8 warranties'), findsOneWidget);
      expect(find.text('Load more (2 left)'), findsOneWidget);

      await tester.tap(find.text('Load more (2 left)'));
      await tester.pumpAndSettle();
      expect(find.textContaining('Load more'), findsNothing);
    });
  });
}
