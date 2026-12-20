import 'package:flutter/material.dart';

import '../strings.dart';
import '../theme/app_theme.dart';
import '../theme/tokens.dart';

enum TrustStatus {
  active,
  expiringSoon,
  expired,
  inReview,
  declined,
}

/// Pill status badge pairing a dot colour and text label (`docs/05-DESIGN_THEME.md`).
class StatusChip extends StatelessWidget {
  const StatusChip({
    super.key,
    required this.status,
    this.daysRemaining = 0,
  });

  final TrustStatus status;
  final int daysRemaining;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final ({Color background, Color foreground, String label}) spec =
        switch (status) {
      TrustStatus.active => (
          background: palette.successSoft,
          foreground: palette.success,
          label: AppStrings.statusActive,
        ),
      TrustStatus.expiringSoon => (
          background: palette.warningSoft,
          foreground: palette.warning,
          label: AppStrings.statusExpiringInDays(daysRemaining),
        ),
      TrustStatus.expired => (
          background: palette.neutralSoft,
          foreground: palette.textSecondary,
          label: AppStrings.statusExpired,
        ),
      TrustStatus.inReview => (
          background: palette.infoSoft,
          foreground: palette.info,
          label: AppStrings.statusInReview,
        ),
      TrustStatus.declined => (
          background: palette.dangerSoft,
          foreground: palette.danger,
          label: AppStrings.statusDeclined,
        ),
    };

    return Semantics(
      label: spec.label,
      child: Container(
        height: AppSizes.chipHeight,
        padding: const EdgeInsets.symmetric(horizontal: AppSpace.s),
        decoration: BoxDecoration(
          color: spec.background,
          borderRadius: BorderRadius.circular(AppRadius.pill),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Container(
              width: AppSizes.chipDotSize,
              height: AppSizes.chipDotSize,
              decoration: BoxDecoration(
                color: spec.foreground,
                shape: BoxShape.circle,
              ),
            ),
            const SizedBox(width: AppSpace.xs),
            Text(
              spec.label,
              style: AppTypography.chipLabel(spec.foreground),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ),
      ),
    );
  }
}
