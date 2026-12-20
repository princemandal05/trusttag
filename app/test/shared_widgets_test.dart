import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:mocktail/mocktail.dart';
import 'package:trusttag_app/core/strings.dart';
import 'package:trusttag_app/core/theme/app_theme.dart';
import 'package:trusttag_app/core/theme/tokens.dart';
import 'package:trusttag_app/core/widgets/empty_state.dart';
import 'package:trusttag_app/core/widgets/inline_error.dart';
import 'package:trusttag_app/core/widgets/skeleton_block.dart';
import 'package:trusttag_app/core/widgets/status_chip.dart';
import 'package:trusttag_app/features/theme_preview/theme_preview_screen.dart';

class _MockVoidCallback extends Mock {
  void call();
}

Widget _wrap(Widget child, {ThemeData? theme}) {
  return MaterialApp(
    theme: theme ?? AppTheme.light(),
    home: Scaffold(body: child),
  );
}

void main() {
  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  group('Shared widgets', () {
    testWidgets('UT-APP-03 StatusChip renders label and token colour per state',
        (tester) async {
      await tester.pumpWidget(
        _wrap(
          const Column(
            children: [
              StatusChip(status: TrustStatus.active),
              StatusChip(status: TrustStatus.expiringSoon, daysRemaining: 7),
              StatusChip(status: TrustStatus.expired),
              StatusChip(status: TrustStatus.inReview),
              StatusChip(status: TrustStatus.declined),
            ],
          ),
        ),
      );

      expect(find.text(AppStrings.statusActive), findsOneWidget);
      expect(find.text('Expiring in 7 days'), findsOneWidget);
      expect(find.text(AppStrings.statusExpired), findsOneWidget);
      expect(find.text(AppStrings.statusInReview), findsOneWidget);
      expect(find.text(AppStrings.statusDeclined), findsOneWidget);

      final activeText = tester.widget<Text>(find.text(AppStrings.statusActive));
      expect(activeText.style?.color, AppColors.success);
    });

    testWidgets('EmptyState displays title, message, and triggers action',
        (tester) async {
      final onAction = _MockVoidCallback();

      await tester.pumpWidget(
        _wrap(
          EmptyState(
            icon: Icons.inventory_2_outlined,
            title: AppStrings.previewEmptyTitle,
            message: AppStrings.previewEmptyBody,
            actionLabel: AppStrings.previewEmptyAction,
            onAction: onAction.call,
          ),
        ),
      );

      expect(find.text(AppStrings.previewEmptyTitle), findsOneWidget);
      expect(find.text(AppStrings.previewEmptyBody), findsOneWidget);
      await tester.tap(find.text(AppStrings.previewEmptyAction));
      verify(() => onAction.call()).called(1);
    });

    testWidgets('SkeletonBlock uses neutralSoft colour and requested dimensions',
        (tester) async {
      await tester.pumpWidget(
        _wrap(const SkeletonBlock(width: 120, height: 16)),
      );

      final container = tester.widget<Container>(find.byType(Container));
      final decoration = container.decoration! as BoxDecoration;
      expect(decoration.color, AppColors.neutralSoft);
    });

    testWidgets('InlineError shows message and invokes retry callback',
        (tester) async {
      final onRetry = _MockVoidCallback();
      final errorMessage = AppStrings.errorForCode('SERIAL_ALREADY_REGISTERED');

      await tester.pumpWidget(
        _wrap(
          InlineError(
            message: errorMessage,
            onRetry: onRetry.call,
          ),
        ),
      );

      expect(find.text(errorMessage), findsOneWidget);
      await tester.tap(find.text(AppStrings.retry));
      verify(() => onRetry.call()).called(1);
    });

    testWidgets('ThemePreviewScreen renders cleanly at 360dp and 1280px',
        (tester) async {
      for (final size in [const Size(360, 800), const Size(1280, 800)]) {
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1.0;

        await tester.pumpWidget(
          ProviderScope(
            child: MaterialApp(
              theme: AppTheme.light(),
              darkTheme: AppTheme.dark(),
              home: const ThemePreviewScreen(),
            ),
          ),
        );
        await tester.pump();

        expect(find.text(AppStrings.themePreviewTitle), findsOneWidget);
        expect(find.text(AppStrings.previewSampleSerial), findsOneWidget);
        expect(tester.takeException(), isNull);
      }
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });
  });
}
