import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'core/router/app_router.dart';
import 'core/strings.dart';
import 'core/theme/app_theme.dart';

class TrustTagApp extends ConsumerWidget {
  const TrustTagApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final router = ref.watch(appRouterProvider);
    final themeMode = ref.watch(themeModeProvider);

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
