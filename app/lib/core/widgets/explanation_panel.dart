import 'package:flutter/material.dart';

import '../../data/models/trusttag_models.dart';
import '../strings.dart';
import '../theme/app_theme.dart';
import '../theme/tokens.dart';

/// Explainable AI panel titled "How this was decided" (`docs/05-DESIGN_THEME.md`).
class ExplanationPanel extends StatelessWidget {
  const ExplanationPanel({
    super.key,
    required this.explanation,
  });

  final ExplanationRecord explanation;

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
                  AppStrings.howDecidedTitle,
                  style: textTheme.titleMedium,
                ),
              ),
              if (explanation.advisory)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpace.s,
                    vertical: AppSpace.xs,
                  ),
                  decoration: BoxDecoration(
                    color: palette.infoSoft,
                    borderRadius: BorderRadius.circular(AppRadius.pill),
                  ),
                  child: Text(
                    AppStrings.advisoryLabel,
                    style: AppTypography.chipLabel(palette.info),
                  ),
                ),
            ],
          ),
          if (explanation.advisory) ...[
            const SizedBox(height: AppSpace.xs),
            Text(
              AppStrings.advisoryDisclaimer,
              style: textTheme.bodySmall,
            ),
          ],
          const SizedBox(height: AppSpace.m),
          Text(AppStrings.factsUsedHeading, style: textTheme.labelLarge),
          const SizedBox(height: AppSpace.xs),
          for (final fact in explanation.factsUsed)
            Padding(
              padding: const EdgeInsets.only(bottom: AppSpace.xs),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox(
                    width: AppSizes.skeletonTitleWidth,
                    child: Text(fact.key, style: textTheme.bodySmall),
                  ),
                  Expanded(
                    child: Text(
                      fact.value,
                      style: AppTypography.mono(palette.textPrimary),
                    ),
                  ),
                ],
              ),
            ),
          if (explanation.clausesUsed.isNotEmpty) ...[
            const SizedBox(height: AppSpace.m),
            Text(AppStrings.policyClausesHeading, style: textTheme.labelLarge),
            const SizedBox(height: AppSpace.xs),
            for (final clause in explanation.clausesUsed)
              Padding(
                padding: const EdgeInsets.only(bottom: AppSpace.s),
                child: Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(AppSpace.s),
                  decoration: BoxDecoration(
                    color: palette.background,
                    borderRadius: BorderRadius.circular(AppRadius.input),
                    border: Border.all(
                      color: palette.border,
                      width: AppSizes.borderWidth,
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${clause.id} • ${clause.heading}',
                        style: AppTypography.mono(palette.primary),
                      ),
                      const SizedBox(height: AppSpace.xs),
                      Text(clause.text, style: textTheme.bodyMedium),
                    ],
                  ),
                ),
              ),
          ],
          const SizedBox(height: AppSpace.m),
          Text(AppStrings.reasoningHeading, style: textTheme.labelLarge),
          const SizedBox(height: AppSpace.xs),
          for (var i = 0; i < explanation.reasoningSteps.length; i++)
            Padding(
              padding: const EdgeInsets.only(bottom: AppSpace.xs),
              child: Text(
                '${i + 1}. ${explanation.reasoningSteps[i]}',
                style: textTheme.bodyMedium,
              ),
            ),
        ],
      ),
    );
  }
}
