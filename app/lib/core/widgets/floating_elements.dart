import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import '../theme/tokens.dart';
import 'skeleton_block.dart';

/// Soft rounded lazy-loaded thumbnail wrapper for bundled clay 3D assets.
/// Downscales decoded bitmaps via `cacheWidth`/`cacheHeight`, shows a skeleton
/// shimmer placeholder until the first frame decodes, fades in smoothly, and
/// falls back to a crisp tinted icon if an asset cannot be loaded.
class ClayAssetThumb extends StatelessWidget {
  const ClayAssetThumb({
    super.key,
    required this.assetPath,
    required this.size,
    required this.fallbackIcon,
    required this.fallbackColor,
    required this.fallbackBg,
    this.borderRadius = AppRadius.input,
  });

  final String assetPath;
  final double size;
  final IconData fallbackIcon;
  final Color fallbackColor;
  final Color fallbackBg;
  final double borderRadius;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final dpr = MediaQuery.devicePixelRatioOf(context);
    final decodePx = (size * dpr).round().clamp(32, 512);

    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: fallbackBg,
        borderRadius: BorderRadius.circular(borderRadius),
        border: Border.all(
          color: palette.border,
          width: AppSizes.neonBorderWidth,
        ),
        boxShadow: [
          BoxShadow(
            color: palette.shadow,
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
          BoxShadow(
            color: palette.neonGlowSoft,
            blurRadius: 12,
            spreadRadius: 0,
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(borderRadius),
        child: Image.asset(
          assetPath,
          width: size,
          height: size,
          cacheWidth: decodePx,
          cacheHeight: decodePx,
          fit: BoxFit.cover,
          gaplessPlayback: true,
          filterQuality: FilterQuality.medium,
          excludeFromSemantics: true,
          frameBuilder: (context, child, frame, wasSynchronouslyLoaded) {
            if (wasSynchronouslyLoaded) return child;
            final loaded = frame != null;
            return Stack(
              fit: StackFit.expand,
              children: [
                if (!loaded)
                  SkeletonBlock(
                    width: size,
                    height: size,
                  ),
                AnimatedOpacity(
                  opacity: loaded ? 1 : 0,
                  duration: const Duration(milliseconds: 200),
                  curve: Curves.easeOut,
                  child: child,
                ),
              ],
            );
          },
          errorBuilder: (_, _, _) => Center(
            child: Icon(
              fallbackIcon,
              size: size * 0.45,
              color: fallbackColor,
            ),
          ),
        ),
      ),
    );
  }
}

/// Decorative floating clay + dimmed neon badge that gently settles into place
/// on load without looping forever (keeps pumpAndSettle and battery happy).
class FloatingTrustChip extends StatelessWidget {
  const FloatingTrustChip({
    super.key,
    required this.icon,
    required this.label,
    required this.accentColor,
    this.tiltDegrees = 0,
    this.driftOffset = AppSpace.s,
    this.durationMs = 700,
  });

  final IconData icon;
  final String label;
  final Color accentColor;
  final double tiltDegrees;
  final double driftOffset;
  final int durationMs;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return IgnorePointer(
      child: TweenAnimationBuilder<double>(
        tween: Tween<double>(begin: 1, end: 0),
        duration: Duration(milliseconds: durationMs),
        curve: Curves.easeOutCubic,
        builder: (context, value, child) {
          return Transform.translate(
            offset: Offset(0, value * driftOffset),
            child: Transform.rotate(
              angle: tiltDegrees * math.pi / 180,
              child: Opacity(
                opacity: 1 - (value * 0.65),
                child: child,
              ),
            ),
          );
        },
        child: Container(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpace.m,
            vertical: AppSpace.s,
          ),
          decoration: BoxDecoration(
            color: palette.glassSurface,
            borderRadius: BorderRadius.circular(AppRadius.pill),
            border: Border.all(
              color: palette.border,
              width: AppSizes.neonBorderWidth,
            ),
            boxShadow: [
              BoxShadow(
                color: palette.shadow,
                blurRadius: 14,
                offset: const Offset(0, 6),
              ),
              BoxShadow(
                color: palette.neonGlowSoft,
                blurRadius: 14,
                spreadRadius: 0,
              ),
            ],
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: AppSizes.iconDense, color: accentColor),
              const SizedBox(width: AppSpace.xs),
              Text(
                label,
                style: AppTypography.chipLabel(palette.textPrimary),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Ambient floating backdrop layer for the Sign-In screen:
/// - Always shows soft radial glow orbs.
/// - On wider viewports (>= 860 px), shows 4 small tilted floating trust
///   chips tucked neatly near the outer edges, never overlapping the form.
class FloatingAmbientBackdrop extends StatelessWidget {
  const FloatingAmbientBackdrop({super.key});

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return IgnorePointer(
      child: LayoutBuilder(
        builder: (context, constraints) {
          final showFloatingChips =
              constraints.maxWidth >= AppSizes.floatingWideBreakpoint;
          return Stack(
            children: [
              Positioned(
                top: -AppSpace.xxxxl,
                right: -AppSpace.xxl,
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
                bottom: -AppSpace.xxxl,
                left: -AppSpace.xl,
                child: Container(
                  width: AppSizes.heroOrbSmall,
                  height: AppSizes.heroOrbSmall,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: palette.heroOrbTeal,
                  ),
                ),
              ),
              if (showFloatingChips) ...[
                Positioned(
                  top: AppSpace.xxxxl,
                  left: AppSpace.xxxl,
                  child: FloatingTrustChip(
                    icon: Icons.verified_user_outlined,
                    label: 'Brand Verified',
                    accentColor: palette.success,
                    tiltDegrees: -5,
                    driftOffset: AppSpace.m,
                    durationMs: 650,
                  ),
                ),
                Positioned(
                  bottom: AppSpace.xxxxl,
                  left: AppSpace.xxxxl,
                  child: FloatingTrustChip(
                    icon: Icons.qr_code_2_rounded,
                    label: 'Instant QR',
                    accentColor: palette.accentIndigo,
                    tiltDegrees: 4,
                    driftOffset: AppSpace.l,
                    durationMs: 850,
                  ),
                ),
                Positioned(
                  top: AppSpace.xxxxl + AppSpace.xxl,
                  right: AppSpace.xxxl,
                  child: FloatingTrustChip(
                    icon: Icons.receipt_long_outlined,
                    label: 'Invoice Vault',
                    accentColor: palette.accentTeal,
                    tiltDegrees: 5,
                    driftOffset: AppSpace.m,
                    durationMs: 750,
                  ),
                ),
                Positioned(
                  bottom: AppSpace.xxxxl + AppSpace.l,
                  right: AppSpace.xxxxl,
                  child: FloatingTrustChip(
                    icon: Icons.auto_awesome_outlined,
                    label: 'AI Assistant',
                    accentColor: palette.primary,
                    tiltDegrees: -4,
                    driftOffset: AppSpace.l,
                    durationMs: 950,
                  ),
                ),
              ],
            ],
          );
        },
      ),
    );
  }
}
