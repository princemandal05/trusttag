import 'dart:ui';

import 'package:flutter/material.dart';

import '../theme/tokens.dart';

/// Real frosted glass surface combining BackdropFilter blur with soft clay rim
/// or crisp red neon glowing boundary.
class GlassSurface extends StatelessWidget {
  const GlassSurface({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(AppSpace.m),
    this.borderRadius = AppRadius.card,
    this.useSurfaceTint = false,
    this.useNeonBorder = false,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final double borderRadius;
  final bool useSurfaceTint;
  final bool useNeonBorder;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final radius = BorderRadius.circular(borderRadius);
    return ClipRRect(
      borderRadius: radius,
      child: BackdropFilter(
        filter: ImageFilter.blur(
          sigmaX: AppSizes.glassBlurSigma,
          sigmaY: AppSizes.glassBlurSigma,
        ),
        child: Container(
          padding: padding,
          decoration: BoxDecoration(
            color: useSurfaceTint ? palette.glassSurface : palette.glassFill,
            borderRadius: radius,
            border: Border.all(
              color: useNeonBorder ? palette.neonBorder : palette.glassBorder,
              width: useNeonBorder
                  ? AppSizes.neonBorderWidth
                  : AppSizes.clayRimWidth,
            ),
          ),
          child: child,
        ),
      ),
    );
  }
}

/// Clay + glass ambient backdrop wrapper for the login screen & hero sections.
class HeroBackdrop extends StatelessWidget {
  const HeroBackdrop({
    super.key,
    required this.child,
    this.borderRadius = const BorderRadius.all(Radius.circular(AppRadius.hero)),
    this.padding = const EdgeInsets.all(AppSpace.l),
    this.withShadow = true,
  });

  final Widget child;
  final BorderRadius borderRadius;
  final EdgeInsetsGeometry padding;
  final bool withShadow;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        borderRadius: borderRadius,
        boxShadow: withShadow ? AppDecorations.softShadow(palette) : null,
      ),
      child: ClipRRect(
        borderRadius: borderRadius,
        child: Stack(
          children: [
            Positioned.fill(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [palette.primaryDeep, palette.primaryBright],
                  ),
                ),
              ),
            ),
            Positioned(
              top: -AppSpace.xxl,
              right: -AppSpace.xl,
              child: Container(
                width: AppSizes.heroOrbLarge,
                height: AppSizes.heroOrbLarge,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: palette.heroOrbLight,
                ),
              ),
            ),
            Positioned(
              bottom: -AppSpace.xxl,
              left: -AppSpace.l,
              child: Container(
                width: AppSizes.heroOrbSmall,
                height: AppSizes.heroOrbSmall,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: palette.heroOrbTeal,
                ),
              ),
            ),
            Padding(padding: padding, child: child),
          ],
        ),
      ),
    );
  }
}
