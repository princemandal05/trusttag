import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:trusttag_app/core/theme/app_theme.dart';
import 'package:trusttag_app/features/admin/presentation/admin_console.dart';
import 'package:trusttag_app/features/assistant/presentation/assistant_screen.dart';
import 'package:trusttag_app/features/auth/presentation/login_screen.dart';
import 'package:trusttag_app/features/catalogue/presentation/manufacturer_console.dart';
import 'package:trusttag_app/features/claims/presentation/claims_screen.dart';
import 'package:trusttag_app/features/issuance/presentation/retailer_console.dart';
import 'package:trusttag_app/features/profile/presentation/profile_screen.dart';

void main() {
  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  final screens = <String, Widget>{
    'LoginScreen': const LoginScreen(),
    'AssistantScreen': const Scaffold(body: AssistantScreen()),
    'ClaimsScreen': const Scaffold(body: ClaimsScreen()),
    'ProfileScreen': const Scaffold(body: ProfileScreen()),
    'RetailerConsole': const RetailerConsole(),
    'ManufacturerConsole': const ManufacturerConsole(),
    'AdminConsole': const AdminConsole(),
  };

  for (final size in [const Size(360, 800), const Size(1280, 900)]) {
    group('Responsive layout at ${size.width.toInt()}x${size.height.toInt()}', () {
      for (final entry in screens.entries) {
        testWidgets('${entry.key} renders with zero overflow', (tester) async {
          tester.view.physicalSize = size;
          tester.view.devicePixelRatio = 1.0;
          addTearDown(tester.view.resetPhysicalSize);
          addTearDown(tester.view.resetDevicePixelRatio);

          await tester.pumpWidget(
            ProviderScope(
              child: MaterialApp(
                theme: AppTheme.light(),
                home: entry.value,
              ),
            ),
          );
          await tester.pumpAndSettle();

          expect(tester.takeException(), isNull);
        });
      }
    });
  }
}
