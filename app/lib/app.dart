import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'core/router/app_router.dart';
import 'core/strings.dart';
import 'core/theme/app_theme.dart';
import 'data/firebase/auth_service.dart';
import 'data/mock/mock_state.dart';

class TrustTagApp extends ConsumerWidget {
  const TrustTagApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final router = ref.watch(appRouterProvider);
    final themeMode = ref.watch(themeModeProvider);

    // Automatically hydrate live Firestore records when a real user signs in
    // and clear back to defaults on sign-out.
    ref.listen<AuthSession?>(activeAuthSessionProvider, (prev, next) {
      if (next != null && next.uid != prev?.uid) {
        ref.read(mockAppProvider.notifier).syncLiveSession(next);
      } else if (next == null && prev != null) {
        ref.read(mockAppProvider.notifier).resetToLocalDefaults();
      }
    });

    final activeTheme =
        themeMode == ThemeMode.dark ? AppTheme.dark() : AppTheme.light();

    return MaterialApp.router(
      title: AppStrings.appName,
      debugShowCheckedModeBanner: false,
      theme: activeTheme,
      themeMode: themeMode,
      routerConfig: router,
    );
  }
}
