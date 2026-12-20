import 'package:flutter/material.dart';

import '../../data/models/trusttag_models.dart';
import '../strings.dart';
import '../theme/app_theme.dart';
import '../theme/tokens.dart';
import '../utils/formatters.dart';

/// Vertical step trace for an explainable workflow run (`docs/05-DESIGN_THEME.md`).
class WorkflowTimeline extends StatelessWidget {
  const WorkflowTimeline({
    super.key,
    required this.run,
  });

  final WorkflowRun run;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final textTheme = Theme.of(context).textTheme;

    return Container(
      width: double.infinity,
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
                child: Text(
                  AppStrings.workflowTimelineTitle,
                  style: textTheme.titleMedium,
                ),
              ),
              Text(run.id, style: AppTypography.mono(palette.textSecondary)),
            ],
          ),
          const SizedBox(height: AppSpace.xs),
          Text(run.subjectLabel, style: textTheme.bodyMedium),
          const SizedBox(height: AppSpace.m),
          for (var i = 0; i < run.steps.length; i++)
            _TimelineStepRow(
              step: run.steps[i],
              isLast: i == run.steps.length - 1,
            ),
        ],
      ),
    );
  }
}

class _TimelineStepRow extends StatelessWidget {
  const _TimelineStepRow({
    required this.step,
    required this.isLast,
  });

  final WorkflowStep step;
  final bool isLast;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final textTheme = Theme.of(context).textTheme;

    final ({IconData icon, Color color, Color background}) spec =
        switch (step.status) {
      WorkflowStepStatus.ok => (
          icon: Icons.check_circle_outline,
          color: palette.success,
          background: palette.surface,
        ),
      WorkflowStepStatus.failed => (
          icon: Icons.cancel_outlined,
          color: palette.danger,
          background: palette.dangerSoft,
        ),
      WorkflowStepStatus.skipped => (
          icon: Icons.remove_circle_outline,
          color: palette.textTertiary,
          background: palette.surface,
        ),
    };

    return Padding(
      padding: EdgeInsets.only(bottom: isLast ? 0 : AppSpace.s),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(AppSpace.s),
        decoration: BoxDecoration(
          color: spec.background,
          borderRadius: BorderRadius.circular(AppRadius.input),
          border: Border.all(
            color: step.status == WorkflowStepStatus.failed
                ? palette.danger
                : palette.border,
            width: AppSizes.borderWidth,
          ),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(spec.icon, size: AppSizes.iconDense, color: spec.color),
            const SizedBox(width: AppSpace.s),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(step.name, style: AppTypography.label(spec.color)),
                  const SizedBox(height: AppSpace.xs),
                  Text(step.detail, style: textTheme.bodyMedium),
                ],
              ),
            ),
            const SizedBox(width: AppSpace.s),
            Text(
              Formatters.formatTimeIst(step.at),
              style: textTheme.bodySmall,
            ),
          ],
        ),
      ),
    );
  }
}
