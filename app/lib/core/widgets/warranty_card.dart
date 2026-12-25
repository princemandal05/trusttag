import 'package:flutter/material.dart';

import '../../data/models/trusttag_models.dart';
import '../strings.dart';
import '../theme/app_theme.dart';
import '../theme/tokens.dart';
import '../utils/formatters.dart';
import 'floating_elements.dart';
import 'pressable_scale.dart';
import 'verification_badge.dart';

/// Compact claymorphism + glassmorphism warranty card with fixed thumbnail
/// height so cards stay well-proportioned across mobile and desktop grids.
class WarrantyCard extends StatelessWidget {
  const WarrantyCard({
    super.key,
    required this.warranty,
    required this.now,
    required this.onTap,
  });

  final WarrantyRecord warranty;
  final DateTime now;
  final VoidCallback onTap;

  ({Color bg, Color bgEnd, Color fg, IconData icon}) _thumbSpec(
    AppPalette palette,
  ) {
    return switch (warranty.category) {
      'television' => (
          bg: palette.thumbTv,
          bgEnd: palette.accentTealSoft,
          fg: palette.accentTeal,
          icon: Icons.tv_rounded,
        ),
      'laptop' => (
          bg: palette.thumbLaptop,
          bgEnd: palette.accentIndigoSoft,
          fg: palette.accentIndigo,
          icon: Icons.laptop_mac_rounded,
        ),
      'refrigerator' => (
          bg: palette.thumbFridge,
          bgEnd: palette.warningSoft,
          fg: palette.warning,
          icon: Icons.kitchen_rounded,
        ),
      _ => (
          bg: palette.thumbWashing,
          bgEnd: palette.primarySoft,
          fg: palette.accentIndigo,
          icon: Icons.local_laundry_service_rounded,
        ),
    };
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final textTheme = Theme.of(context).textTheme;
    final daysLeft = Formatters.daysUntil(warranty.expiresOn, now);
    final bool isExpired =
        warranty.status == StoredWarrantyStatus.expired || daysLeft < 0;
    final bool isExpiring = !isExpired && daysLeft <= 30;
    final String badgeLabel = isExpired
        ? 'EXPIRED'
        : (isExpiring ? '${daysLeft}d left' : 'ACTIVE');
    final thumb = _thumbSpec(palette);
    final initial = warranty.brand.isNotEmpty
        ? warranty.brand.substring(0, 1).toUpperCase()
        : 'T';

    return Semantics(
      button: true,
      label: '${warranty.brand} ${warranty.model}, ${warranty.serialDisplay}',
      child: PressableScale(
        onTap: onTap,
        child: Container(
          decoration: AppDecorations.card(palette),
          child: Material(
            color: Colors.transparent,
            borderRadius: BorderRadius.circular(AppRadius.card),
            child: InkWell(
              onTap: onTap,
              borderRadius: BorderRadius.circular(AppRadius.card),
              child: Padding(
                padding: const EdgeInsets.all(AppSpace.m),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SizedBox(
                      height: AppSizes.cardThumbHeight,
                      width: double.infinity,
                      child: Container(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                            colors: [thumb.bg, thumb.bgEnd],
                          ),
                          borderRadius: BorderRadius.circular(AppRadius.input),
                          border: Border.all(
                            color: palette.border,
                            width: AppSizes.clayRimWidth,
                          ),
                        ),
                        child: Stack(
                          children: [
                            Center(
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: AppSpace.m,
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    ClayAssetThumb(
                                      assetPath: AppAssets.forCategory(
                                        warranty.category,
                                      ),
                                      size: AppSizes.cardMiniImageSize,
                                      fallbackIcon: thumb.icon,
                                      fallbackColor: thumb.fg,
                                      fallbackBg: palette.surface,
                                      borderRadius: AppRadius.input,
                                    ),
                                    const SizedBox(width: AppSpace.m),
                                    Flexible(
                                      child: Column(
                                        mainAxisSize: MainAxisSize.min,
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            warranty.brand.toUpperCase(),
                                            style:
                                                AppTypography.caption(thumb.fg),
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                          ),
                                          Text(
                                            warranty.serialDisplay,
                                            style: AppTypography.mono(
                                              palette.textPrimary,
                                            ),
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                            Positioned(
                              right: AppSpace.s,
                              bottom: AppSpace.s,
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: AppSpace.s,
                                  vertical: AppSpace.xs,
                                ),
                                decoration: BoxDecoration(
                                  color: isExpiring
                                      ? palette.warning
                                      : (isExpired
                                          ? palette.textSecondary
                                          : palette.badgeOverlay),
                                  borderRadius:
                                      BorderRadius.circular(AppRadius.pill),
                                  border: Border.all(
                                    color: palette.glassBorder,
                                    width: AppSizes.borderWidth,
                                  ),
                                ),
                                child: Text(
                                  badgeLabel,
                                  style: AppTypography.chipLabel(
                                    AppColors.onPrimary,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: AppSpace.s),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          width: AppSizes.avatarSize,
                          height: AppSizes.avatarSize,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: thumb.bg,
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: palette.border,
                              width: AppSizes.clayRimWidth,
                            ),
                            boxShadow: AppDecorations.softShadow(palette),
                          ),
                          child: Text(
                            initial,
                            style: AppTypography.label(thumb.fg),
                          ),
                        ),
                        const SizedBox(width: AppSpace.s),
                        Expanded(
                          child: ConstrainedBox(
                            constraints: const BoxConstraints(
                              minHeight: AppSizes.avatarSize,
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  warranty.model,
                                  style: textTheme.labelLarge?.copyWith(
                                    fontWeight: FontWeight.w600,
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                                const SizedBox(height: AppSpace.xs),
                                Text(
                                  '${warranty.brand} • ${warranty.retailerName} • ${AppStrings.labelExpires} ${Formatters.formatIndiaDate(warranty.expiresOn)}',
                                  style: textTheme.bodySmall,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                ),
                                const SizedBox(height: AppSpace.s),
                                VerificationBadge(
                                  level: warranty.verificationLevel,
                                ),
                              ],
                            ),
                          ),
                        ),
                        IconButton(
                          visualDensity: VisualDensity.compact,
                          padding: EdgeInsets.zero,
                          constraints: const BoxConstraints(),
                          icon: Icon(
                            Icons.more_vert,
                            size: AppSizes.iconDense,
                            color: palette.textSecondary,
                          ),
                          onPressed: onTap,
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
