import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:trusttag_app/core/theme/app_theme.dart';
import 'package:trusttag_app/core/widgets/skeleton_loaders.dart';
import 'package:trusttag_app/core/widgets/warranty_card.dart';
import 'package:trusttag_app/data/mock/mock_state.dart';
import 'package:trusttag_app/features/wallet/presentation/wallet_home_screen.dart';

void main() {
  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  group('Skeleton loaders', () {
    testWidgets('renders claim, detail, and tile skeletons without overflow',
        (tester) async {
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light(),
          home: const Scaffold(
            body: SingleChildScrollView(
              child: Column(
                children: [
                  WarrantyCardSkeleton(),
                  ClaimCardSkeleton(),
                  DetailScreenSkeleton(),
                  ListTileSkeleton(),
                ],
              ),
            ),
          ),
        ),
      );

      expect(tester.takeException(), isNull);
    });

    testWidgets(
        'WalletHomeScreen swaps between WarrantyGridSkeleton and WarrantyCards',
        (tester) async {
      tester.view.physicalSize = const Size(1280, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final container = ProviderContainer();
      addTearDown(container.dispose);

      container.read(walletLoadingProvider.notifier).setLoading(true);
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

      expect(find.byType(WarrantyGridSkeleton), findsOneWidget);
      expect(find.byType(WarrantyCard), findsNothing);

      container.read(walletLoadingProvider.notifier).setLoading(false);
      await tester.pumpAndSettle();

      expect(find.byType(WarrantyGridSkeleton), findsNothing);
      expect(find.byType(WarrantyCard), findsWidgets);
    });
  });
}
