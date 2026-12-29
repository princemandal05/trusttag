import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../router/app_router.dart';
import '../router/page_transitions.dart';
import '../strings.dart';
import '../theme/app_theme.dart';
import '../theme/tokens.dart';
import '../widgets/glass_surface.dart';
import '../../data/firebase/auth_service.dart';

class ShellDestination {
  const ShellDestination({
    required this.label,
    required this.icon,
    required this.selectedIcon,
    required this.body,
  });

  final String label;
  final IconData icon;
  final IconData selectedIcon;
  final Widget body;
}

/// Adaptive shell used by all 4 roles:
/// - Compact (< 600 dp): bottom `NavigationBar`
/// - Medium (600–1099 dp): `NavigationRail`
/// - Expanded (>= 1100 px): fixed 240 px left sidebar (`docs/05-DESIGN_THEME.md`)
class RoleAdaptiveShell extends ConsumerStatefulWidget {
  const RoleAdaptiveShell({
    super.key,
    required this.title,
    required this.accountLabel,
    required this.destinations,
    this.initialIndex = 0,
  });

  final String title;
  final String accountLabel;
  final List<ShellDestination> destinations;
  final int initialIndex;

  @override
  ConsumerState<RoleAdaptiveShell> createState() => _RoleAdaptiveShellState();
}

class _RoleAdaptiveShellState extends ConsumerState<RoleAdaptiveShell> {
  late int _index = widget.initialIndex;

  Future<void> _signOut() async {
    await ref.read(trustTagAuthServiceProvider).signOut();
    ref.read(activeAuthSessionProvider.notifier).setSession(null);
    ref.read(stubAuthRoleProvider.notifier).setRole(UserRole.signedOut);
    if (mounted) {
      context.go(AppRoutes.signIn);
    }
  }

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    final palette = context.palette;
    final current = widget.destinations[_index];
    final isDark = Theme.of(context).brightness == Brightness.dark;

    final themeToggle = IconButton(
      tooltip: AppStrings.toggleThemeLabel,
      onPressed: () => ref.read(themeModeProvider.notifier).toggle(),
      icon: Icon(
        isDark ? Icons.light_mode_outlined : Icons.dark_mode_outlined,
        size: AppSizes.iconDefault,
      ),
    );
    final signOutButton = IconButton(
      tooltip: AppStrings.signOutAction,
      onPressed: _signOut,
      icon: const Icon(Icons.logout_outlined, size: AppSizes.iconDefault),
    );

    if (width < AppSizes.compactBreakpoint) {
      return Scaffold(
        appBar: AppBar(
          title: Row(
            children: [
              Container(
                width: AppSizes.logoBadgeWidth,
                height: AppSizes.logoBadgeHeight,
                decoration: BoxDecoration(
                  color: palette.primary,
                  borderRadius: BorderRadius.circular(AppSpace.xs),
                ),
                child: const Icon(
                  Icons.verified_user_rounded,
                  color: AppColors.onPrimary,
                  size: AppSizes.skeletonLineHeight,
                ),
              ),
              const SizedBox(width: AppSpace.s),
              Expanded(
                child: Text(
                  widget.title,
                  style: AppTypography.title(palette.textPrimary),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
          actions: [themeToggle, signOutButton, const SizedBox(width: AppSpace.xs)],
        ),
        body: AnimatedSwitcher(
          duration: kTrustTagTabDuration,
          switchInCurve: Curves.easeOutCubic,
          switchOutCurve: Curves.easeInCubic,
          child: KeyedSubtree(
            key: ValueKey<int>(_index),
            child: current.body,
          ),
        ),
        bottomNavigationBar: GlassSurface(
          useSurfaceTint: true,
          borderRadius: 0,
          padding: EdgeInsets.zero,
          child: DecoratedBox(
            decoration: BoxDecoration(
              border: Border(
                top: BorderSide(
                  color: palette.border,
                  width: AppSizes.borderWidth,
                ),
              ),
            ),
            child: NavigationBar(
              selectedIndex: _index,
              onDestinationSelected: (i) => setState(() => _index = i),
              destinations: [
                for (final d in widget.destinations)
                  NavigationDestination(
                    icon: Icon(d.icon),
                    selectedIcon: Icon(d.selectedIcon),
                    label: d.label,
                  ),
              ],
            ),
          ),
        ),
      );
    }

    return Scaffold(
      body: Row(
        children: [
          if (width >= AppSizes.expandedBreakpoint)
            _DesktopSidebar(
              accountLabel: widget.accountLabel,
              destinations: widget.destinations,
              selectedIndex: _index,
              onSelect: (i) => setState(() => _index = i),
              onSignOut: _signOut,
            )
          else
            NavigationRail(
              selectedIndex: _index,
              labelType: NavigationRailLabelType.all,
              onDestinationSelected: (i) => setState(() => _index = i),
              destinations: [
                for (final d in widget.destinations)
                  NavigationRailDestination(
                    icon: Icon(d.icon),
                    selectedIcon: Icon(d.selectedIcon),
                    label: Text(d.label),
                  ),
              ],
            ),
          VerticalDivider(
            color: palette.border,
            width: AppSizes.borderWidth,
          ),
          Expanded(
            child: Column(
              children: [
                Container(
                  height: AppSizes.topBarHeight,
                  padding: const EdgeInsets.symmetric(horizontal: AppSpace.xl),
                  decoration: BoxDecoration(
                    color: palette.glassSurface,
                    border: Border(
                      bottom: BorderSide(
                        color: palette.border,
                        width: AppSizes.borderWidth,
                      ),
                    ),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          current.label,
                          style: Theme.of(context).textTheme.titleLarge,
                        ),
                      ),
                      themeToggle,
                      signOutButton,
                    ],
                  ),
                ),
                Expanded(
                  child: AnimatedSwitcher(
                    duration: kTrustTagTabDuration,
                    switchInCurve: Curves.easeOutCubic,
                    switchOutCurve: Curves.easeInCubic,
                    child: KeyedSubtree(
                      key: ValueKey<int>(_index),
                      child: current.body,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _DesktopSidebar extends StatelessWidget {
  const _DesktopSidebar({
    required this.accountLabel,
    required this.destinations,
    required this.selectedIndex,
    required this.onSelect,
    required this.onSignOut,
  });

  final String accountLabel;
  final List<ShellDestination> destinations;
  final int selectedIndex;
  final ValueChanged<int> onSelect;
  final VoidCallback onSignOut;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final textTheme = Theme.of(context).textTheme;

    return Material(
      color: palette.surface,
      child: SizedBox(
        width: AppSizes.sidebarWidth,
        child: Padding(
          padding: const EdgeInsets.all(AppSpace.l),
          child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                Icons.verified_user_outlined,
                color: palette.primary,
                size: AppSizes.iconDefault,
              ),
              const SizedBox(width: AppSpace.s),
              Expanded(
                child: Text(
                  AppStrings.appName,
                  style: textTheme.titleLarge,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpace.xl),
          for (var i = 0; i < destinations.length; i++)
            Padding(
              padding: const EdgeInsets.only(bottom: AppSpace.xs),
              child: ListTile(
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(AppRadius.input),
                ),
                selected: i == selectedIndex,
                selectedTileColor: palette.primarySoft,
                leading: Icon(
                  i == selectedIndex
                      ? destinations[i].selectedIcon
                      : destinations[i].icon,
                  color: i == selectedIndex
                      ? palette.primary
                      : palette.textSecondary,
                  size: AppSizes.iconDense,
                ),
                title: Text(
                  destinations[i].label,
                  style: textTheme.labelLarge?.copyWith(
                    color: i == selectedIndex
                        ? palette.primary
                        : palette.textPrimary,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                onTap: () => onSelect(i),
              ),
            ),
          const Spacer(),
          Divider(color: palette.border, height: AppSizes.borderWidth),
          const SizedBox(height: AppSpace.m),
          Text(accountLabel, style: textTheme.bodySmall),
          const SizedBox(height: AppSpace.s),
          SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              onPressed: onSignOut,
              icon: const Icon(Icons.logout_outlined, size: AppSizes.iconDense),
              label: const Text(AppStrings.signOutAction),
            ),
          ),
        ],
      ),
        ),
      ),
    );
  }
}
