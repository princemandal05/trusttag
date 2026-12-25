import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:trusttag_app/core/theme/app_theme.dart';
import 'package:trusttag_app/core/utils/debouncer.dart';
import 'package:trusttag_app/features/wallet/presentation/wallet_home_screen.dart';

void main() {
  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  group('Debouncer', () {
    testWidgets('coalesces rapid calls and fires only once after delay',
        (tester) async {
      final debouncer = Debouncer(delay: const Duration(milliseconds: 250));
      var calls = 0;
      String? lastValue;

      debouncer.run(() {
        calls += 1;
        lastValue = 'a';
      });
      await tester.pump(const Duration(milliseconds: 100));
      debouncer.run(() {
        calls += 1;
        lastValue = 'as';
      });
      await tester.pump(const Duration(milliseconds: 150));
      debouncer.run(() {
        calls += 1;
        lastValue = 'aster';
      });

      // Not yet fired before final 250ms elapses.
      expect(calls, 0);
      expect(debouncer.isPending, isTrue);

      await tester.pump(const Duration(milliseconds: 249));
      expect(calls, 0);

      await tester.pump(const Duration(milliseconds: 1));
      expect(calls, 1);
      expect(lastValue, 'aster');
      expect(debouncer.isPending, isFalse);

      debouncer.dispose();
    });

    testWidgets('cancel prevents pending callback from running',
        (tester) async {
      final debouncer = Debouncer(delay: const Duration(milliseconds: 250));
      var fired = false;

      debouncer.run(() => fired = true);
      debouncer.cancel();
      await tester.pump(const Duration(milliseconds: 500));

      expect(fired, isFalse);
      expect(debouncer.isPending, isFalse);
    });
  });

  group('WalletHomeScreen debounced search', () {
    testWidgets('waits 250ms before filtering warranties and clears cleanly',
        (tester) async {
      tester.view.physicalSize = const Size(1280, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp(
            theme: AppTheme.light(),
            home: const Scaffold(body: WalletHomeScreen()),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('4 warranties'), findsOneWidget);

      await tester.enterText(find.byType(TextField), 'zzznomatch');
      await tester.pump(const Duration(milliseconds: 100));
      // Still showing unfiltered count while debounce timer is pending.
      expect(find.text('4 warranties'), findsOneWidget);

      await tester.pump(const Duration(milliseconds: 200));
      await tester.pumpAndSettle();
      expect(find.text('0 warranties'), findsOneWidget);

      await tester.tap(find.byIcon(Icons.close_rounded));
      await tester.pumpAndSettle();
      expect(find.text('4 warranties'), findsOneWidget);
    });
  });
}
