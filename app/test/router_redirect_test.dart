import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:trusttag_app/app.dart';
import 'package:trusttag_app/core/router/app_router.dart';
import 'package:trusttag_app/core/strings.dart';

void main() {
  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  group('UT-APP-06 Role-based router redirect', () {
    test('signed out redirects protected routes to /sign-in', () {
      expect(resolveRoleRedirect(UserRole.signedOut, '/customer'), '/sign-in');
      expect(resolveRoleRedirect(UserRole.signedOut, '/admin'), '/sign-in');
      expect(resolveRoleRedirect(UserRole.signedOut, '/sign-in'), isNull);
      expect(resolveRoleRedirect(UserRole.signedOut, '/theme-preview'), isNull);
    });

    test('customer cannot access business or admin routes', () {
      expect(resolveRoleRedirect(UserRole.customer, '/retailer'), '/customer');
      expect(
        resolveRoleRedirect(UserRole.customer, '/manufacturer'),
        '/customer',
      );
      expect(resolveRoleRedirect(UserRole.customer, '/admin'), '/customer');
      expect(resolveRoleRedirect(UserRole.customer, '/sign-in'), '/customer');
      expect(resolveRoleRedirect(UserRole.customer, '/customer'), isNull);
    });

    test('retailer, manufacturer, and admin stay inside own routes', () {
      expect(resolveRoleRedirect(UserRole.retailer, '/admin'), '/retailer');
      expect(resolveRoleRedirect(UserRole.retailer, '/retailer'), isNull);
      expect(
        resolveRoleRedirect(UserRole.manufacturer, '/customer'),
        '/manufacturer',
      );
      expect(
        resolveRoleRedirect(UserRole.manufacturer, '/manufacturer'),
        isNull,
      );
      expect(resolveRoleRedirect(UserRole.admin, '/retailer'), '/admin');
      expect(resolveRoleRedirect(UserRole.admin, '/admin'), isNull);
    });

    testWidgets('TrustTagApp redirects customer away from /admin',
        (tester) async {
      final container = ProviderContainer();
      addTearDown(container.dispose);

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: const TrustTagApp(),
        ),
      );
      await tester.pumpAndSettle();

      container.read(stubAuthRoleProvider.notifier).setRole(UserRole.customer);
      container.read(appRouterProvider).go(AppRoutes.admin);
      await tester.pumpAndSettle();

      expect(find.text(AppStrings.walletGreeting), findsOneWidget);
      expect(find.text(AppStrings.adminHomeTitle), findsNothing);
    });
  });
}
