import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/router/app_router.dart';
import '../../../core/strings.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/tokens.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/empty_state.dart';
import '../../../core/widgets/glass_surface.dart';
import '../../../data/firebase/auth_service.dart';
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
            SizedBox(
              height: AppSizes.buttonDesktopHeight,
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      AppStrings.notificationsHeading,
                      style: textTheme.titleMedium,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  Visibility(
                    visible: appState.hasUnreadNotifications,
                    maintainSize: true,
                    maintainAnimation: true,
                    maintainState: true,
                    child: TextButton(
                      onPressed: appState.hasUnreadNotifications
                          ? () {
                              final messenger = ScaffoldMessenger.of(context);
                              ref
                                  .read(mockAppProvider.notifier)
                                  .markAllNotificationsReadOptimistic(
                                    onError: (_) => messenger.showSnackBar(
                                      const SnackBar(
                                        content: Text(
                                          'Could not mark notifications read. Changes reverted.',
                                        ),
                                      ),
                                    ),
                                  );
                            }
                          : null,
                      child: const Text(AppStrings.markAllReadAll),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSpace.s),
            if (appState.notifications.isEmpty)
              const EmptyState(
                icon: Icons.notifications_none,
                title: AppStrings.noNotificationsTitle,
                message: AppStrings.noNotificationsBody,
              )
            else
              for (final n in appState.notifications) ...[
                InkWell(
                  borderRadius: BorderRadius.circular(AppRadius.card),
                  onTap: () {
                    final messenger = ScaffoldMessenger.of(context);
                    ref
                        .read(mockAppProvider.notifier)
                        .markNotificationReadOptimistic(
                          n.id,
                          onError: (_) => messenger.showSnackBar(
                            const SnackBar(
                              content: Text(
                                'Could not update notification. Change reverted.',
                              ),
                            ),
                          ),
                        );
                  },
                  child: Container(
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
                          color:
                              n.isRead ? palette.textTertiary : palette.primary,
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
                      onTap: () => _showExportDialog(context, ref),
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
                      onTap: () => _confirmDelete(context, ref),
                    ),
                    Divider(color: palette.border, height: AppSizes.borderWidth),
                    ListTile(
                      leading: const Icon(Icons.logout_outlined),
                      title: const Text(AppStrings.signOutAction),
                      onTap: () async {
                        await ref.read(trustTagAuthServiceProvider).signOut();
                        ref.read(activeAuthSessionProvider.notifier).setSession(null);
                        ref
                            .read(stubAuthRoleProvider.notifier)
                            .setRole(UserRole.signedOut);
                        if (!context.mounted) return;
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

  Future<void> _showExportDialog(BuildContext context, WidgetRef ref) async {
    final messenger = ScaffoldMessenger.of(context);
    String json;
    try {
      json = await ref.read(mockAppProvider.notifier).exportMyDataLive();
    } on Object catch (err) {
      if (!context.mounted) return;
      messenger.showSnackBar(
        SnackBar(content: Text('Could not export data: $err')),
      );
      return;
    }
    if (!context.mounted) return;
    final palette = context.palette;
    showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text(AppStrings.exportJsonTitle),
        content: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: AppSizes.dialogMaxWidth),
          child: SingleChildScrollView(
            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.all(AppSpace.m),
              decoration: BoxDecoration(
                color: palette.surfaceMuted,
                borderRadius: BorderRadius.circular(AppRadius.input),
                border: Border.all(
                  color: palette.border,
                  width: AppSizes.borderWidth,
                ),
              ),
              child: SelectableText(
                json,
                style: AppTypography.mono(palette.textPrimary),
              ),
            ),
          ),
        ),
        actions: [
          FilledButton.icon(
            onPressed: () async {
              await Clipboard.setData(ClipboardData(text: json));
              if (!dialogContext.mounted) return;
              Navigator.of(dialogContext).pop();
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text(AppStrings.exportDoneMessage)),
              );
            },
            icon: const Icon(Icons.copy_rounded, size: AppSizes.iconDense),
            label: const Text(AppStrings.copyJsonAction),
          ),
          OutlinedButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text(AppStrings.close),
          ),
        ],
      ),
    );
  }

  void _confirmDelete(BuildContext context, WidgetRef ref) {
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
            onPressed: () async {
              final messenger = ScaffoldMessenger.of(context);
              try {
                await ref
                    .read(mockAppProvider.notifier)
                    .deletePersonalDataLive();
                if (!dialogContext.mounted) return;
                Navigator.of(dialogContext).pop();
                messenger.showSnackBar(
                  const SnackBar(content: Text(AppStrings.deleteDoneMessage)),
                );
              } on Object catch (err) {
                if (!dialogContext.mounted) return;
                Navigator.of(dialogContext).pop();
                messenger.showSnackBar(
                  SnackBar(content: Text('Could not delete data: $err')),
                );
              }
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
