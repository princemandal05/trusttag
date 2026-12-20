import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/shell/business_shell.dart';
import '../../../core/strings.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/tokens.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/metric_tile.dart';
import '../../../core/widgets/status_chip.dart';
import '../../../core/widgets/workflow_timeline.dart';
import '../../../data/mock/mock_state.dart';
import '../../../data/models/trusttag_models.dart';

/// Admin console: business verification, flags, audit log, and workflow traces.
class AdminConsole extends StatelessWidget {
  const AdminConsole({super.key});

  @override
  Widget build(BuildContext context) {
    return const RoleAdaptiveShell(
      title: AppStrings.adminHomeTitle,
      accountLabel: 'TrustTag Admin',
      destinations: [
        ShellDestination(
          label: AppStrings.navVerification,
          icon: Icons.verified_user_outlined,
          selectedIcon: Icons.verified_user,
          body: _AdminVerificationTab(),
        ),
        ShellDestination(
          label: AppStrings.navAudit,
          icon: Icons.flag_outlined,
          selectedIcon: Icons.flag,
          body: _AdminAuditTab(),
        ),
        ShellDestination(
          label: AppStrings.navWorkflows,
          icon: Icons.timeline_outlined,
          selectedIcon: Icons.timeline,
          body: _AdminWorkflowsTab(),
        ),
      ],
    );
  }
}

class _AdminVerificationTab extends ConsumerWidget {
  const _AdminVerificationTab();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(mockAppProvider);
    final palette = context.palette;
    final textTheme = Theme.of(context).textTheme;

    return ListView(
      padding: const EdgeInsets.all(AppSpace.l),
      children: [
        Row(
          children: [
            Expanded(
              child: MetricTile(
                label: 'Warranties',
                value: '${state.warranties.length}',
                icon: Icons.inventory_2_outlined,
              ),
            ),
            const SizedBox(width: AppSpace.s),
            Expanded(
              child: MetricTile(
                label: 'Claims',
                value: '${state.claims.length}',
                icon: Icons.assignment_outlined,
                accentColor: palette.info,
              ),
            ),
            const SizedBox(width: AppSpace.s),
            Expanded(
              child: MetricTile(
                label: 'Flags',
                value: '${state.flags.length}',
                icon: Icons.flag_outlined,
                accentColor: palette.warning,
              ),
            ),
          ],
        ),
        const SizedBox(height: AppSpace.l),
        for (final b in state.businesses) ...[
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
                Row(
                  children: [
                    Expanded(
                      child: Text(b.name, style: textTheme.titleMedium),
                    ),
                    StatusChip(
                      status: switch (b.status) {
                        BusinessStatus.verified => TrustStatus.active,
                        BusinessStatus.pending => TrustStatus.inReview,
                        _ => TrustStatus.declined,
                      },
                    ),
                  ],
                ),
                const SizedBox(height: AppSpace.xs),
                Text(
                  '${b.kind} • ${b.city} • ${b.contact}',
                  style: textTheme.bodyMedium,
                ),
                const SizedBox(height: AppSpace.m),
                Wrap(
                  spacing: AppSpace.s,
                  runSpacing: AppSpace.s,
                  children: [
                    FilledButton(
                      onPressed: () => ref
                          .read(mockAppProvider.notifier)
                          .decideBusiness(b.id, BusinessStatus.verified),
                      child: const Text(AppStrings.verifyBusinessAction),
                    ),
                    OutlinedButton(
                      onPressed: () => ref
                          .read(mockAppProvider.notifier)
                          .decideBusiness(b.id, BusinessStatus.rejected),
                      child: const Text(AppStrings.rejectAction),
                    ),
                    OutlinedButton(
                      style: OutlinedButton.styleFrom(
                        foregroundColor: palette.danger,
                      ),
                      onPressed: () => ref
                          .read(mockAppProvider.notifier)
                          .decideBusiness(b.id, BusinessStatus.suspended),
                      child: const Text(AppStrings.suspendAction),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpace.m),
        ],
      ],
    );
  }
}

class _AdminAuditTab extends ConsumerWidget {
  const _AdminAuditTab();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(mockAppProvider);
    final palette = context.palette;
    final textTheme = Theme.of(context).textTheme;

    return ListView(
      padding: const EdgeInsets.all(AppSpace.l),
      children: [
        Text(AppStrings.flaggedHeading, style: textTheme.titleMedium),
        const SizedBox(height: AppSpace.s),
        for (final f in state.flags) ...[
          Container(
            padding: const EdgeInsets.all(AppSpace.m),
            decoration: BoxDecoration(
              color: palette.warningSoft,
              borderRadius: BorderRadius.circular(AppRadius.card),
              border: Border.all(
                color: palette.warning,
                width: AppSizes.borderWidth,
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(f.kind, style: AppTypography.mono(palette.warning)),
                const SizedBox(height: AppSpace.xs),
                Text(f.detail, style: textTheme.bodyMedium),
                Text(
                  '${f.retailerName} • ${Formatters.formatTimeIst(f.at)}',
                  style: textTheme.bodySmall,
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpace.s),
        ],
        const SizedBox(height: AppSpace.l),
        Text(AppStrings.auditLogHeading, style: textTheme.titleMedium),
        const SizedBox(height: AppSpace.s),
        for (final log in state.auditLogs) ...[
          Container(
            padding: const EdgeInsets.all(AppSpace.m),
            decoration: BoxDecoration(
              color: palette.surface,
              borderRadius: BorderRadius.circular(AppRadius.input),
              border: Border.all(
                color: palette.border,
                width: AppSizes.borderWidth,
              ),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        log.action,
                        style: AppTypography.mono(palette.primary),
                      ),
                      Text(
                        '${log.actorRole} • ${log.subjectId}',
                        style: textTheme.bodySmall,
                      ),
                    ],
                  ),
                ),
                Text(
                  Formatters.formatTimeIst(log.at),
                  style: textTheme.bodySmall,
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpace.s),
        ],
      ],
    );
  }
}

class _AdminWorkflowsTab extends ConsumerWidget {
  const _AdminWorkflowsTab();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final runs = ref.watch(mockAppProvider).workflowRuns;
    return ListView(
      padding: const EdgeInsets.all(AppSpace.l),
      children: [
        for (final run in runs) ...[
          WorkflowTimeline(run: run),
          const SizedBox(height: AppSpace.m),
        ],
      ],
    );
  }
}
