import 'package:flutter/material.dart';

import '../strings.dart';
import '../theme/app_theme.dart';
import '../theme/tokens.dart';

/// Rounded inline error notice using danger colours, icon halo, and retry CTA.
class InlineError extends StatelessWidget {
  const InlineError({
    super.key,
    required this.message,
    this.onRetry,
    this.retryLabel = AppStrings.retry,
  });

  final String message;
  final VoidCallback? onRetry;
  final String retryLabel;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;

    return Semantics(
      liveRegion: true,
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(AppSpace.m),
        decoration: BoxDecoration(
          color: palette.dangerSoft,
          borderRadius: BorderRadius.circular(AppRadius.card),
          border: Border.all(
            color: palette.danger,
            width: AppSizes.borderWidth,
          ),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Container(
              padding: const EdgeInsets.all(AppSpace.s),
              decoration: BoxDecoration(
                color: palette.surface,
                shape: BoxShape.circle,
              ),
              child: Icon(
                Icons.error_outline,
                size: AppSizes.iconDense,
                color: palette.danger,
                semanticLabel: AppStrings.errorIconLabel,
              ),
            ),
            const SizedBox(width: AppSpace.s),
            Expanded(
              child: Text(
                message,
                style: AppTypography.bodySmall(palette.danger),
                textAlign: TextAlign.left,
              ),
            ),
            if (onRetry != null) ...[
              const SizedBox(width: AppSpace.s),
              TextButton(
                onPressed: onRetry,
                style: TextButton.styleFrom(
                  foregroundColor: palette.danger,
                  padding: const EdgeInsets.symmetric(horizontal: AppSpace.m),
                  minimumSize: const Size(0, AppSizes.buttonDesktopHeight),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(AppRadius.pill),
                  ),
                ),
                child: Text(
                  retryLabel,
                  style: AppTypography.label(palette.danger),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
