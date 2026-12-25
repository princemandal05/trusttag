import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:trusttag_app/core/strings.dart';
import 'package:trusttag_app/core/theme/app_theme.dart';
import 'package:trusttag_app/core/widgets/empty_state.dart';
import 'package:trusttag_app/data/mock/mock_state.dart';
import 'package:trusttag_app/features/admin/presentation/admin_console.dart';
import 'package:trusttag_app/features/assistant/presentation/assistant_screen.dart';
import 'package:trusttag_app/features/catalogue/presentation/manufacturer_console.dart';
import 'package:trusttag_app/features/claims/presentation/claims_screen.dart';
import 'package:trusttag_app/features/issuance/presentation/retailer_console.dart';
import 'package:trusttag_app/features/wallet/presentation/wallet_home_screen.dart';

class _EmptyMockAppNotifier extends MockAppNotifier {
  @override
  MockAppState build() => MockAppState(
        warranties: const [],
        products: const [],
        plans: const [],
        authorisations: const [],
        claims: const [],
        workflowRuns: const [],
        businesses: const [],
        flags: const [],
        auditLogs: const [],
        notifications: const [],
        messagesByWarranty: const {},
      );
}

void main() {
  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  group('Proper empty states across all roles', () {
    testWidgets('Wallet shows context-aware filter empty state and resets',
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

      await tester.enterText(find.byType(TextField), 'no-such-serial-xyz');
      await tester.pump(const Duration(milliseconds: 300));
      await tester.pumpAndSettle();

      expect(find.text(AppStrings.noMatchingWarrantiesTitle), findsOneWidget);
      await tester.tap(find.text(AppStrings.clearFiltersAction));
      await tester.pumpAndSettle();
      expect(find.text(AppStrings.noMatchingWarrantiesTitle), findsNothing);
      expect(find.text('4 warranties'), findsOneWidget);
    });

    testWidgets('Empty state renders without crashing when all data is empty',
        (tester) async {
      tester.view.physicalSize = const Size(1280, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final screens = <Widget>[
        const Scaffold(body: WalletHomeScreen()),
        const Scaffold(body: AssistantScreen()),
        const Scaffold(body: ClaimsScreen()),
        const RetailerConsole(),
        const ManufacturerConsole(),
        const AdminConsole(),
      ];

      for (final screen in screens) {
        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              mockAppProvider.overrideWith(_EmptyMockAppNotifier.new),
            ],
            child: MaterialApp(
              theme: AppTheme.light(),
              home: screen,
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.byType(EmptyState), findsWidgets);
        expect(tester.takeException(), isNull);
      }
    });
  });
}
