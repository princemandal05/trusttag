import 'package:flutter/material.dart';

import '../theme/tokens.dart';

/// Left-aligned empty state with icon, title, explanation, and optional action.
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
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            icon,
            size: AppSizes.iconDefault,
            color: palette.textTertiary,
            semanticLabel: title,
          ),
          const SizedBox(height: AppSpace.s),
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
