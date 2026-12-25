import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:trusttag_app/core/theme/app_theme.dart';
import 'package:trusttag_app/core/theme/tokens.dart';
import 'package:trusttag_app/core/widgets/floating_elements.dart';
import 'package:trusttag_app/features/wallet/presentation/wallet_home_screen.dart';

void main() {
  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  group('ClayAssetThumb lazy decoding', () {
    testWidgets('wraps AssetImage in ResizeImage scaled by devicePixelRatio',
        (tester) async {
      tester.view.devicePixelRatio = 2.0;
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light(),
          home: const Scaffold(
            body: Center(
              child: ClayAssetThumb(
                assetPath: AppAssets.catWashing,
                size: 68,
                fallbackIcon: Icons.local_laundry_service_rounded,
                fallbackColor: AppColors.accentIndigo,
                fallbackBg: AppColors.thumbWashing,
              ),
            ),
          ),
        ),
      );

      final image = tester.widget<Image>(find.byType(Image));
      expect(image.gaplessPlayback, isTrue);
      expect(image.image, isA<ResizeImage>());
      final resized = image.image as ResizeImage;
      expect(resized.width, 136);
      expect(resized.height, 136);
      expect(tester.takeException(), isNull);
    });
  });

  group('WalletHomeScreen lazy sliver layout', () {
    testWidgets('uses SliverGrid on wide desktop and SliverList on 360dp mobile',
        (tester) async {
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      // Wide desktop -> lazy SliverGrid
      tester.view.physicalSize = const Size(1280, 900);
      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp(
            theme: AppTheme.light(),
            home: const Scaffold(body: WalletHomeScreen()),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byType(SliverGrid), findsOneWidget);
      expect(tester.takeException(), isNull);

      // Compact mobile -> lazy SliverList
      tester.view.physicalSize = const Size(360, 800);
      await tester.pumpAndSettle();
      expect(find.byType(SliverList), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });
}
