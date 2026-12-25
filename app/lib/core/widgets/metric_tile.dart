import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import '../theme/tokens.dart';

/// Rounded elevated summary metric tile with a circular tinted icon badge.
class MetricTile extends StatelessWidget {
  const MetricTile({
    super.key,
    required this.label,
    required this.value,
    required this.icon,
    this.accentColor,
    this.accentBackground,
  });

  final String label;
  final String value;
  final IconData icon;
  final Color? accentColor;
  final Color? accentBackground;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final textTheme = Theme.of(context).textTheme;
    final iconColor = accentColor ?? palette.primary;
    final iconBg = accentBackground ?? palette.surfaceMuted;

    return Container(
      padding: const EdgeInsets.all(AppSpace.m),
      decoration: AppDecorations.card(palette),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: AppSizes.avatarSize,
            height: AppSizes.avatarSize,
            decoration: BoxDecoration(
              color: iconBg,
              shape: BoxShape.circle,
              border: Border.all(
                color: palette.border,
                width: AppSizes.borderWidth,
              ),
              boxShadow: [
                BoxShadow(
                  color: palette.neonGlowSoft,
                  blurRadius: 8,
                  spreadRadius: 0,
                ),
              ],
            ),
            child: Icon(icon, size: AppSizes.iconDense, color: iconColor),
          ),
          const SizedBox(height: AppSpace.s),
          Text(value, style: AppTypography.title(palette.textPrimary)),
          const SizedBox(height: AppSpace.xs),
          Text(
            label,
            style: textTheme.bodySmall,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }
}
