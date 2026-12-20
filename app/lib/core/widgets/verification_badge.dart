import 'package:flutter/material.dart';

import '../../data/models/trusttag_models.dart';
import '../strings.dart';
import '../theme/app_theme.dart';
import '../theme/tokens.dart';

/// Outlined badge next to a product name indicating how far to trust the record.
/// Tapping opens a one-sentence explanation (`docs/05-DESIGN_THEME.md`).
class VerificationBadge extends StatelessWidget {
  const VerificationBadge({
    super.key,
    required this.level,
  });

  final VerificationLevel level;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final ({IconData icon, Color color, String label, String explanation}) spec =
        switch (level) {
      VerificationLevel.brandVerified => (
          icon: Icons.verified_user_outlined,
          color: palette.success,
          label: AppStrings.verifyBrand,
          explanation: AppStrings.verifyBrandExplain,
        ),
      VerificationLevel.retailerIssued => (
          icon: Icons.storefront_outlined,
          color: palette.textSecondary,
          label: AppStrings.verifyRetailer,
          explanation: AppStrings.verifyRetailerExplain,
        ),
      VerificationLevel.customerUploaded => (
          icon: Icons.upload_file_outlined,
          color: palette.textSecondary,
          label: AppStrings.verifyUploaded,
          explanation: AppStrings.verifyUploadedExplain,
        ),
    };

    return Semantics(
      button: true,
      label: spec.label,
      child: InkWell(
        borderRadius: BorderRadius.circular(AppRadius.pill),
        onTap: () {
          showDialog<void>(
            context: context,
            builder: (dialogContext) => AlertDialog(
              title: Text(spec.label),
              content: Text(
                spec.explanation,
                style: Theme.of(dialogContext).textTheme.bodyMedium,
              ),
              actions: [
                OutlinedButton(
                  onPressed: () => Navigator.of(dialogContext).pop(),
                  child: const Text(AppStrings.close),
                ),
              ],
            ),
          );
        },
        child: Container(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpace.s,
            vertical: AppSpace.xs,
          ),
          decoration: BoxDecoration(
            color: palette.surface,
            borderRadius: BorderRadius.circular(AppRadius.pill),
            border: Border.all(
              color: palette.hairline,
              width: AppSizes.borderWidth,
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                spec.icon,
                size: AppSizes.iconDense,
                color: spec.color,
              ),
              const SizedBox(width: AppSpace.xs),
              Flexible(
                child: Text(
                  spec.label,
                  style: AppTypography.chipLabel(spec.color),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
