import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../features/admin/presentation/admin_console.dart';
import '../../features/auth/presentation/login_screen.dart';
import '../../features/catalogue/presentation/manufacturer_console.dart';
import '../../features/issuance/presentation/retailer_console.dart';
import '../../features/theme_preview/theme_preview_screen.dart';
import '../shell/customer_shell.dart';
import 'page_transitions.dart';

/// Stub user roles for the frontend prototype. Real auth replaces this in Phase 1.
enum UserRole {
  signedOut,
  customer,
  retailer,
  manufacturer,
  admin,
}

class AppRoutes {
  const AppRoutes._();

  static const String signIn = '/sign-in';
  static const String customer = '/customer';
  static const String retailer = '/retailer';
  static const String manufacturer = '/manufacturer';
  static const String admin = '/admin';
  static const String themePreview = '/theme-preview';

  static String homeForRole(UserRole role) {
    return switch (role) {
      UserRole.signedOut => signIn,
      UserRole.customer => customer,
      UserRole.retailer => retailer,
      UserRole.manufacturer => manufacturer,
      UserRole.admin => admin,
    };
  }
}

/// Pure redirect function so role guards can be unit-tested deterministically.
String? resolveRoleRedirect(UserRole role, String location) {
  if (location == AppRoutes.themePreview) {
    return null;
  }

  if (role == UserRole.signedOut) {
    return location == AppRoutes.signIn ? null : AppRoutes.signIn;
  }

  final home = AppRoutes.homeForRole(role);
  if (location == '/' || location == AppRoutes.signIn) {
    return home;
  }

  if (!location.startsWith(home)) {
    return home;
  }

  return null;
}

class StubAuthRoleNotifier extends Notifier<UserRole> {
  @override
  UserRole build() => UserRole.signedOut;

  void setRole(UserRole role) {
    state = role;
  }
}

final stubAuthRoleProvider =
    NotifierProvider<StubAuthRoleNotifier, UserRole>(StubAuthRoleNotifier.new);

class ThemeModeNotifier extends Notifier<ThemeMode> {
  @override
  ThemeMode build() => ThemeMode.light;

  void toggle() {
    state = state == ThemeMode.light ? ThemeMode.dark : ThemeMode.light;
  }
}

final themeModeProvider =
    NotifierProvider<ThemeModeNotifier, ThemeMode>(ThemeModeNotifier.new);

class _RouterRefreshNotifier extends ChangeNotifier {
  void refresh() => notifyListeners();
}

final appRouterProvider = Provider<GoRouter>((ref) {
  final refreshNotifier = _RouterRefreshNotifier();
  ref.onDispose(refreshNotifier.dispose);
  ref.listen<UserRole>(stubAuthRoleProvider, (_, _) {
    refreshNotifier.refresh();
  });

  return GoRouter(
    initialLocation: AppRoutes.signIn,
    refreshListenable: refreshNotifier,
    redirect: (context, state) {
      final role = ref.read(stubAuthRoleProvider);
      return resolveRoleRedirect(role, state.matchedLocation);
    },
    routes: [
      GoRoute(
        path: AppRoutes.themePreview,
        pageBuilder: (context, state) => buildTrustTagPage(
          key: state.pageKey,
          child: const ThemePreviewScreen(),
        ),
      ),
      GoRoute(
        path: AppRoutes.signIn,
        pageBuilder: (context, state) => buildTrustTagPage(
          key: state.pageKey,
          child: const LoginScreen(),
        ),
      ),
      GoRoute(
        path: AppRoutes.customer,
        pageBuilder: (context, state) => buildTrustTagPage(
          key: state.pageKey,
          child: const CustomerShell(),
        ),
      ),
      GoRoute(
        path: AppRoutes.retailer,
        pageBuilder: (context, state) => buildTrustTagPage(
          key: state.pageKey,
          child: const RetailerConsole(),
        ),
      ),
      GoRoute(
        path: AppRoutes.manufacturer,
        pageBuilder: (context, state) => buildTrustTagPage(
          key: state.pageKey,
          child: const ManufacturerConsole(),
        ),
      ),
      GoRoute(
        path: AppRoutes.admin,
        pageBuilder: (context, state) => buildTrustTagPage(
          key: state.pageKey,
          child: const AdminConsole(),
        ),
      ),
    ],
  );
});
