import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/router/app_router.dart';
import '../../../core/strings.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/tokens.dart';
import '../../../core/utils/formatters.dart';
import '../../../data/mock/mock_state.dart';

/// Customer profile, notifications inbox, theme toggle, and DPDP privacy actions.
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
          padding: EdgeInsets.all(padding),
          children: [
            Text(AppStrings.profileTitle, style: textTheme.titleLarge),
            const SizedBox(height: AppSpace.l),
            Container(
              padding: const EdgeInsets.all(AppSpace.l),
              decoration: BoxDecoration(
                color: palette.surface,
                borderRadius: BorderRadius.circular(AppRadius.card),
                border: Border.all(
                  color: palette.border,
                  width: AppSizes.borderWidth,
                ),
              ),
              child: Row(
                children: [
                  Container(
                    width: AppSizes.touchTarget,
                    height: AppSizes.touchTarget,
                    decoration: BoxDecoration(
                      color: palette.primarySoft,
                      borderRadius: BorderRadius.circular(AppRadius.pill),
                    ),
                    child: Icon(
                      Icons.person_outline,
                      color: palette.primary,
                      size: AppSizes.iconDefault,
                    ),
                  ),
                  const SizedBox(width: AppSpace.m),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Customer Account', style: textTheme.titleMedium),
                        Text(
                          '+91 ******0001',
                          style: AppTypography.mono(palette.textSecondary),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    tooltip: AppStrings.toggleThemeLabel,
                    onPressed: () =>
                        ref.read(themeModeProvider.notifier).toggle(),
                    icon: Icon(
                      isDark
                          ? Icons.light_mode_outlined
                          : Icons.dark_mode_outlined,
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
                    color: palette.border,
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
            Container(
              padding: const EdgeInsets.all(AppSpace.l),
              decoration: BoxDecoration(
                color: palette.surface,
                borderRadius: BorderRadius.circular(AppRadius.card),
                border: Border.all(
                  color: palette.border,
                  width: AppSizes.borderWidth,
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(AppStrings.privacyHeading, style: textTheme.titleMedium),
                  const SizedBox(height: AppSpace.xs),
                  Text(
                    AppStrings.consentRecordLabel,
                    style: textTheme.bodyMedium,
                  ),
                  const SizedBox(height: AppSpace.m),
                  Wrap(
                    spacing: AppSpace.s,
                    runSpacing: AppSpace.s,
                    children: [
                      OutlinedButton.icon(
                        onPressed: () {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text(AppStrings.exportDoneMessage),
                            ),
                          );
                        },
                        icon: const Icon(
                          Icons.download_outlined,
                          size: AppSizes.iconDense,
                        ),
                        label: const Text(AppStrings.exportDataAction),
                      ),
                      OutlinedButton.icon(
                        onPressed: () => _confirmDelete(context),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: palette.danger,
                        ),
                        icon: const Icon(
                          Icons.delete_outline,
                          size: AppSizes.iconDense,
                        ),
                        label: const Text(AppStrings.deleteDataAction),
                      ),
                      TextButton(
                        onPressed: () {
                          ref
                              .read(stubAuthRoleProvider.notifier)
                              .setRole(UserRole.signedOut);
                          context.go(AppRoutes.signIn);
                        },
                        child: const Text(AppStrings.signOutAction),
                      ),
                    ],
                  ),
                ],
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
