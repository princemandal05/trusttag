import 'package:flutter/material.dart';

import '../strings.dart';
import '../theme/tokens.dart';

/// Placeholder block sized to match the final layout while data loads.
class SkeletonBlock extends StatelessWidget {
  const SkeletonBlock({
    super.key,
    this.width = double.infinity,
    this.height = AppSizes.skeletonLineHeight,
    this.borderRadius = AppRadius.input,
  });

  final double width;
  final double height;
  final double borderRadius;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Semantics(
      label: AppStrings.loadingContent,
      child: Container(
        width: width,
        height: height,
        decoration: BoxDecoration(
          color: palette.neutralSoft,
          borderRadius: BorderRadius.circular(borderRadius),
        ),
      ),
    );
  }
}
