import 'package:flutter/material.dart';

import '../theme/tokens.dart';

/// Rounded empty state card with a soft icon halo, copy, and optional pill CTA.
class EmptyState extends StatelessWidget {
  const EmptyState({
    super.key,
    required this.icon,
    required this.title,
    required this.message,
    this.actionLabel,
    this.onAction,
  });

  final IconData icon;
  final String title;
  final String message;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final textTheme = Theme.of(context).textTheme;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(AppSpace.xl),
      decoration: AppDecorations.card(palette),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: AppSizes.touchTarget,
            height: AppSizes.touchTarget,
            decoration: BoxDecoration(
              color: palette.surfaceMuted,
              shape: BoxShape.circle,
              border: Border.all(
                color: palette.border,
                width: AppSizes.borderWidth,
              ),
              boxShadow: [
                BoxShadow(
                  color: palette.neonGlowSoft,
                  blurRadius: 10,
                  spreadRadius: 0,
                ),
              ],
            ),
            child: Icon(
              icon,
              size: AppSizes.iconDefault,
              color: palette.textSecondary,
              semanticLabel: title,
            ),
          ),
          const SizedBox(height: AppSpace.m),
          Text(
            title,
            style: textTheme.titleMedium,
            textAlign: TextAlign.left,
          ),
          const SizedBox(height: AppSpace.xs),
          Text(
            message,
            style: textTheme.bodyMedium,
            textAlign: TextAlign.left,
          ),
          if (actionLabel != null && onAction != null) ...[
            const SizedBox(height: AppSpace.l),
            OutlinedButton(
              onPressed: onAction,
              child: Text(actionLabel!),
            ),
          ],
        ],
      ),
    );
  }
}
