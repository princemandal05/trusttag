import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../strings.dart';
import '../theme/tokens.dart';
import '../widgets/empty_state.dart';
import 'app_router.dart';

/// Phase 0 placeholder screen showing the active stub role and navigation links.
class RoleStubScreen extends ConsumerWidget {
  const RoleStubScreen({
    super.key,
    required this.title,
    required this.subtitle,
  });

  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final role = ref.watch(stubAuthRoleProvider);
    final isDesktop =
        MediaQuery.sizeOf(context).width >= AppSizes.compactBreakpoint;
    final horizontalPadding = isDesktop ? AppSpace.xxl : AppSpace.l;

    return Scaffold(
      appBar: AppBar(
        title: Text(title),
        actions: [
          IconButton(
            tooltip: AppStrings.toggleThemeLabel,
            onPressed: () => ref.read(themeModeProvider.notifier).toggle(),
            icon: Icon(
              Theme.of(context).brightness == Brightness.dark
                  ? Icons.light_mode_outlined
                  : Icons.dark_mode_outlined,
              size: AppSizes.iconDefault,
            ),
          ),
          const SizedBox(width: AppSpace.s),
        ],
      ),
      body: Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: AppSizes.contentMaxWidth),
          child: SingleChildScrollView(
            padding: EdgeInsets.all(horizontalPadding),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                EmptyState(
                  icon: Icons.verified_user_outlined,
                  title: '${AppStrings.currentRolePrefix}${_roleLabel(role)}',
                  message: subtitle,
                  actionLabel: AppStrings.openThemePreview,
                  onAction: () => context.go(AppRoutes.themePreview),
                ),
                const SizedBox(height: AppSpace.xl),
                Text(
                  AppStrings.switchRoleHeading,
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: AppSpace.s),
                const RoleSwitcherBar(),
              ],
            ),
          ),
        ),
      ),
    );
  }

  static String _roleLabel(UserRole role) {
    return switch (role) {
      UserRole.signedOut => AppStrings.roleSignedOut,
      UserRole.customer => AppStrings.roleCustomer,
      UserRole.retailer => AppStrings.roleRetailer,
      UserRole.manufacturer => AppStrings.roleManufacturer,
      UserRole.admin => AppStrings.roleAdmin,
    };
  }
}

/// Reusable stub role switcher for verifying role-based redirects in Phase 0.
class RoleSwitcherBar extends ConsumerWidget {
  const RoleSwitcherBar({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final currentRole = ref.watch(stubAuthRoleProvider);
    return Wrap(
      spacing: AppSpace.s,
      runSpacing: AppSpace.s,
      children: [
        for (final role in UserRole.values)
          ChoiceChip(
            label: Text(RoleStubScreen._roleLabel(role)),
            selected: currentRole == role,
            onSelected: (_) {
              ref.read(stubAuthRoleProvider.notifier).setRole(role);
              context.go(AppRoutes.homeForRole(role));
            },
          ),
      ],
    );
  }
}
