import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/router/app_router.dart';
import '../../../core/strings.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/tokens.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/glass_surface.dart';
import '../../../data/mock/mock_state.dart';

/// Polished customer profile, notifications inbox, and DPDP privacy settings.
class ProfileScreen extends ConsumerWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final appState = ref.watch(mockAppProvider);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final palette = context.palette;
    final textTheme = Theme.of(context).textTheme;
    final isDesktop =
        MediaQuery.sizeOf(context).width >= AppSizes.compactBreakpoint;
    final padding = isDesktop ? AppSpace.xxl : AppSpace.l;

    return Align(
      alignment: Alignment.topCenter,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: AppSizes.contentMaxWidth),
        child: ListView(
          padding: EdgeInsets.fromLTRB(
            padding,
            padding,
            padding,
            padding + AppSpace.xxxxl + AppSpace.xl,
          ),
          children: [
            HeroBackdrop(
              child: Row(
                children: [
                  GlassSurface(
                    padding: const EdgeInsets.all(AppSpace.m),
                    borderRadius: AppRadius.pill,
                    child: const Icon(
                      Icons.person_rounded,
                      color: AppColors.onPrimary,
                      size: AppSizes.iconHero,
                    ),
                  ),
                  const SizedBox(width: AppSpace.m),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Customer Wallet',
                          style: AppTypography.title(AppColors.onPrimary),
                        ),
                        Text(
                          '+91 ******0001',
                          style: AppTypography.mono(palette.heroSubtext),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSpace.l),
            Text(AppStrings.notificationsHeading, style: textTheme.titleMedium),
            const SizedBox(height: AppSpace.s),
            for (final n in appState.notifications) ...[
              Container(
                padding: const EdgeInsets.all(AppSpace.m),
                decoration: BoxDecoration(
                  color: n.isRead ? palette.surface : palette.primarySoft,
                  borderRadius: BorderRadius.circular(AppRadius.card),
                  border: Border.all(
                    color: n.isRead ? palette.border : palette.primary,
                    width: AppSizes.borderWidth,
                  ),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(
                      n.isRead
                          ? Icons.notifications_none
                          : Icons.notifications_active_outlined,
                      size: AppSizes.iconDense,
                      color: n.isRead ? palette.textTertiary : palette.primary,
                    ),
                    const SizedBox(width: AppSpace.s),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(n.title, style: textTheme.labelLarge),
                          Text(n.body, style: textTheme.bodyMedium),
                          Text(
                            Formatters.formatTimeIst(n.at),
                            style: textTheme.bodySmall,
                          ),
                        ],
                      ),
                    ),
                    if (!n.isRead)
                      TextButton(
                        onPressed: () => ref
                            .read(mockAppProvider.notifier)
                            .markNotificationRead(n.id),
                        child: const Text(AppStrings.markAllRead),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: AppSpace.s),
            ],
            const SizedBox(height: AppSpace.l),
            Text(AppStrings.privacyHeading, style: textTheme.titleMedium),
            const SizedBox(height: AppSpace.s),
            Container(
              decoration: AppDecorations.card(palette),
              child: Material(
                color: Colors.transparent,
                borderRadius: BorderRadius.circular(AppRadius.card),
                child: Column(
                  children: [
                    SwitchListTile(
                      secondary: Icon(
                        isDark
                            ? Icons.dark_mode_outlined
                            : Icons.light_mode_outlined,
                        color: palette.primary,
                      ),
                      title: const Text('Dark theme'),
                      value: isDark,
                      onChanged: (_) =>
                          ref.read(themeModeProvider.notifier).toggle(),
                    ),
                    Divider(color: palette.border, height: AppSizes.borderWidth),
                    ListTile(
                      leading: Icon(
                        Icons.verified_outlined,
                        color: palette.success,
                      ),
                      title: const Text(AppStrings.consentRecordLabel),
                      subtitle: const Text('Stored with timestamp and notice version'),
                    ),
                    Divider(color: palette.border, height: AppSizes.borderWidth),
                    ListTile(
                      leading: Icon(
                        Icons.download_outlined,
                        color: palette.primary,
                      ),
                      title: const Text(AppStrings.exportDataAction),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: () {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text(AppStrings.exportDoneMessage),
                          ),
                        );
                      },
                    ),
                    Divider(color: palette.border, height: AppSizes.borderWidth),
                    ListTile(
                      leading: Icon(
                        Icons.delete_outline,
                        color: palette.danger,
                      ),
                      title: Text(
                        AppStrings.deleteDataAction,
                        style: TextStyle(color: palette.danger),
                      ),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: () => _confirmDelete(context),
                    ),
                    Divider(color: palette.border, height: AppSizes.borderWidth),
                    ListTile(
                      leading: const Icon(Icons.logout_outlined),
                      title: const Text(AppStrings.signOutAction),
                      onTap: () {
                        ref
                            .read(stubAuthRoleProvider.notifier)
                            .setRole(UserRole.signedOut);
                        context.go(AppRoutes.signIn);
                      },
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _confirmDelete(BuildContext context) {
    showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text(AppStrings.deleteConfirmTitle),
        content: const Text(AppStrings.deleteConfirmBody),
        actions: [
          OutlinedButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text(AppStrings.cancel),
          ),
          OutlinedButton(
            onPressed: () {
              Navigator.of(dialogContext).pop();
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text(AppStrings.deleteDoneMessage)),
              );
            },
            style: OutlinedButton.styleFrom(
              foregroundColor: context.palette.danger,
            ),
            child: const Text(AppStrings.deleteDataAction),
          ),
        ],
      ),
    );
  }
}
