import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:trusttag_app/core/strings.dart';
import 'package:trusttag_app/core/theme/app_theme.dart';
import 'package:trusttag_app/features/assistant/presentation/assistant_screen.dart';
import 'package:trusttag_app/features/profile/presentation/profile_screen.dart';
import 'package:trusttag_app/features/wallet/presentation/wallet_home_screen.dart';

void main() {
  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  group('Layout stability (zero shift)', () {
    testWidgets('Wallet search field keeps same width when typing and clearing',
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

      final before = tester.getSize(find.byType(TextField));
      await tester.enterText(find.byType(TextField), 'Aster');
      await tester.pump(const Duration(milliseconds: 300));
      await tester.pumpAndSettle();

      final after = tester.getSize(find.byType(TextField));
      expect(after.width, before.width);
      expect(after.height, before.height);
    });

    testWidgets(
        'Assistant dropdown keeps same width when Clear chat button appears',
        (tester) async {
      tester.view.physicalSize = const Size(1280, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp(
            theme: AppTheme.light(),
            home: const Scaffold(body: AssistantScreen()),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final dropdownFinder = find.byType(DropdownButtonFormField<String>);
      final beforeWidth = tester.getSize(dropdownFinder).width;

      await tester.tap(find.text('Is water damage covered?'));
      await tester.pumpAndSettle();

      final afterWidth = tester.getSize(dropdownFinder).width;
      expect(afterWidth, beforeWidth);
    });

    testWidgets(
        'Profile notifications row keeps same height after Mark all read',
        (tester) async {
      tester.view.physicalSize = const Size(1280, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp(
            theme: AppTheme.light(),
            home: const Scaffold(body: ProfileScreen()),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final headingRow = find
          .ancestor(
            of: find.text(AppStrings.notificationsHeading),
            matching: find.byType(SizedBox),
          )
          .first;
      final beforeHeight = tester.getSize(headingRow).height;

      await tester.tap(find.text(AppStrings.markAllReadAll));
      await tester.pumpAndSettle();

      final afterHeight = tester.getSize(headingRow).height;
      expect(afterHeight, beforeHeight);
    });
  });
}
