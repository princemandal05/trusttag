import 'package:flutter/material.dart';

import '../../data/models/trusttag_models.dart';
import '../strings.dart';
import '../theme/app_theme.dart';
import '../theme/tokens.dart';

/// Explainable AI panel titled "How this was decided" with optional expand/collapse.
class ExplanationPanel extends StatefulWidget {
  const ExplanationPanel({
    super.key,
    required this.explanation,
    this.initiallyExpanded = true,
  });

  final ExplanationRecord explanation;
  final bool initiallyExpanded;

  @override
  State<ExplanationPanel> createState() => _ExplanationPanelState();
}

class _ExplanationPanelState extends State<ExplanationPanel> {
  late bool _expanded = widget.initiallyExpanded;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final textTheme = Theme.of(context).textTheme;
    final explanation = widget.explanation;

    return Container(
      width: double.infinity,
      decoration: AppDecorations.card(palette),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Material(
            color: Colors.transparent,
            borderRadius: BorderRadius.circular(AppRadius.card),
            child: InkWell(
              borderRadius: BorderRadius.circular(AppRadius.card),
              onTap: () => setState(() => _expanded = !_expanded),
              child: Padding(
                padding: const EdgeInsets.all(AppSpace.m),
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(AppSpace.s),
                      decoration: BoxDecoration(
                        color: palette.surfaceMuted,
                        shape: BoxShape.circle,
                      ),
                      child: Icon(
                        Icons.fact_check_outlined,
                        size: AppSizes.iconDense,
                        color: palette.primary,
                      ),
                    ),
                    const SizedBox(width: AppSpace.s),
                    Expanded(
                      child: Text(
                        AppStrings.howDecidedTitle,
                        style: textTheme.labelLarge,
                      ),
                    ),
                    if (explanation.advisory) ...[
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
                      const SizedBox(width: AppSpace.xs),
                    ],
                    AnimatedRotation(
                      turns: _expanded ? 0.5 : 0.0,
                      duration: const Duration(milliseconds: 200),
                      curve: Curves.easeOutCubic,
                      child: Icon(
                        Icons.expand_more,
                        size: AppSizes.iconDense,
                        color: palette.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          AnimatedSize(
            duration: const Duration(milliseconds: 200),
            curve: Curves.easeOutCubic,
            alignment: Alignment.topCenter,
            child: _expanded
                ? Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpace.l,
                0,
                AppSpace.l,
                AppSpace.l,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Divider(color: palette.hairline, height: AppSizes.borderWidth),
                  if (explanation.advisory) ...[
                    const SizedBox(height: AppSpace.s),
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
                    Text(
                      AppStrings.policyClausesHeading,
                      style: textTheme.labelLarge,
                    ),
                    const SizedBox(height: AppSpace.xs),
                    for (final clause in explanation.clausesUsed)
                      Padding(
                        padding: const EdgeInsets.only(bottom: AppSpace.s),
                        child: Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(AppSpace.s),
                          decoration: BoxDecoration(
                            color: palette.surfaceMuted,
                            borderRadius: BorderRadius.circular(AppRadius.input),
                            border: Border.all(
                              color: palette.hairline,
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
            )
                : const SizedBox.shrink(),
          ),
        ],
      ),
    );
  }
}
