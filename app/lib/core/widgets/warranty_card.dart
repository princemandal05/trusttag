import 'package:flutter/material.dart';

import '../../data/models/trusttag_models.dart';
import '../strings.dart';
import '../theme/app_theme.dart';
import '../theme/tokens.dart';
import '../utils/formatters.dart';
import 'status_chip.dart';
import 'verification_badge.dart';

/// DigiLocker-inspired issued warranty card (`docs/05-DESIGN_THEME.md`).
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

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final textTheme = Theme.of(context).textTheme;
    final daysLeft = Formatters.daysUntil(warranty.expiresOn, now);
    final TrustStatus chipStatus;
    if (warranty.status == StoredWarrantyStatus.expired || daysLeft < 0) {
      chipStatus = TrustStatus.expired;
    } else if (daysLeft <= 30) {
      chipStatus = TrustStatus.expiringSoon;
    } else {
      chipStatus = TrustStatus.active;
    }

    return Semantics(
      button: true,
      label: '${warranty.brand} ${warranty.model}, ${warranty.serialDisplay}',
      child: Material(
        color: palette.surface,
        borderRadius: BorderRadius.circular(AppRadius.card),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(AppRadius.card),
          child: Container(
            width: double.infinity,
            padding: const EdgeInsets.all(AppSpace.l),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(AppRadius.card),
              border: Border.all(
                color: palette.border,
                width: AppSizes.borderWidth,
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Text(
                        warranty.model,
                        style: textTheme.titleMedium,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    const SizedBox(width: AppSpace.s),
                    StatusChip(status: chipStatus, daysRemaining: daysLeft),
                  ],
                ),
                const SizedBox(height: AppSpace.xs),
                Text(
                  '${warranty.brand} • ${warranty.retailerName}',
                  style: textTheme.bodyMedium,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: AppSpace.s),
                Wrap(
                  spacing: AppSpace.s,
                  runSpacing: AppSpace.xs,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(AppStrings.labelSerial, style: textTheme.bodySmall),
                    Text(
                      warranty.serialDisplay,
                      style: AppTypography.mono(palette.textPrimary),
                    ),
                    VerificationBadge(level: warranty.verificationLevel),
                  ],
                ),
                const SizedBox(height: AppSpace.s),
                Divider(color: palette.border, height: AppSizes.borderWidth),
                const SizedBox(height: AppSpace.s),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        '${AppStrings.labelPurchased} ${Formatters.formatIndiaDate(warranty.purchaseOn)}',
                        style: textTheme.bodyMedium,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    const SizedBox(width: AppSpace.s),
                    Text(
                      '${AppStrings.labelExpires} ${Formatters.formatIndiaDate(warranty.expiresOn)}',
                      style: AppTypography.label(palette.textPrimary),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
