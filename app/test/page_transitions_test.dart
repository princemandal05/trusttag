import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:trusttag_app/core/router/page_transitions.dart';
import 'package:trusttag_app/core/shell/business_shell.dart';
import 'package:trusttag_app/core/theme/app_theme.dart';

void main() {
  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  group('Smooth page and tab transitions', () {
    testWidgets('TrustTagPageRoute fades and slides smoothly', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light(),
          home: Builder(
            builder: (context) => Scaffold(
              body: ElevatedButton(
                onPressed: () {
                  Navigator.of(context).push(
                    TrustTagPageRoute<void>(
                      builder: (_) => const Scaffold(
                        body: Text('Detail Destination'),
                      ),
                    ),
                  );
                },
                child: const Text('Open'),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Open'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));
      expect(find.byType(FadeTransition), findsWidgets);
      expect(find.byType(SlideTransition), findsWidgets);

      await tester.pumpAndSettle();
      expect(find.text('Detail Destination'), findsOneWidget);
    });

    testWidgets('RoleAdaptiveShell transitions tabs using AnimatedSwitcher',
        (tester) async {
      tester.view.physicalSize = const Size(1280, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp(
            theme: AppTheme.light(),
            home: const RoleAdaptiveShell(
              title: 'Test',
              accountLabel: 'Account',
              destinations: [
                ShellDestination(
                  label: 'First',
                  icon: Icons.looks_one_outlined,
                  selectedIcon: Icons.looks_one,
                  body: Text('Tab One'),
                ),
                ShellDestination(
                  label: 'Second',
                  icon: Icons.looks_two_outlined,
                  selectedIcon: Icons.looks_two,
                  body: Text('Tab Two'),
                ),
              ],
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byType(AnimatedSwitcher), findsOneWidget);

      await tester.tap(find.text('Second'));
      await tester.pump(const Duration(milliseconds: 60));
      expect(find.text('Tab Two'), findsOneWidget);
      await tester.pumpAndSettle();
      expect(find.text('Tab Two'), findsOneWidget);
    });
  });
}
