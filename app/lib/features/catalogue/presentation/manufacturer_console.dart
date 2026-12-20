import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/shell/business_shell.dart';
import '../../../core/strings.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/tokens.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/explanation_panel.dart';
import '../../../core/widgets/status_chip.dart';
import '../../../data/mock/mock_dataset.dart';
import '../../../data/mock/mock_state.dart';
import '../../../data/models/trusttag_models.dart';

/// Manufacturer console: review claims, approve retailers, inspect catalogue.
class ManufacturerConsole extends StatelessWidget {
  const ManufacturerConsole({super.key});

  @override
  Widget build(BuildContext context) {
    return const RoleAdaptiveShell(
      title: AppStrings.manufacturerHomeTitle,
      accountLabel: 'Aster Home Appliances • Verified',
      destinations: [
        ShellDestination(
          label: AppStrings.navClaims,
          icon: Icons.assignment_outlined,
          selectedIcon: Icons.assignment,
          body: _ManufacturerClaimsTab(),
        ),
        ShellDestination(
          label: AppStrings.navAuthorisations,
          icon: Icons.storefront_outlined,
          selectedIcon: Icons.storefront,
          body: _ManufacturerAuthTab(),
        ),
        ShellDestination(
          label: AppStrings.navCatalogue,
          icon: Icons.category_outlined,
          selectedIcon: Icons.category,
          body: _CatalogueTab(),
        ),
      ],
    );
  }
}

class _ManufacturerClaimsTab extends ConsumerWidget {
  const _ManufacturerClaimsTab();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final claims = ref.watch(mockAppProvider).claims;
    final palette = context.palette;
    final textTheme = Theme.of(context).textTheme;

    return ListView(
      padding: const EdgeInsets.all(AppSpace.l),
      children: [
        for (final c in claims) ...[
          Container(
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
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(c.productLabel, style: textTheme.titleMedium),
                    ),
                    StatusChip(
                      status: switch (c.status) {
                        ClaimStatus.approvedByManufacturer => TrustStatus.active,
                        ClaimStatus.declinedByManufacturer =>
                          TrustStatus.declined,
                        ClaimStatus.moreInfoNeeded => TrustStatus.expiringSoon,
                        _ => TrustStatus.inReview,
                      },
                    ),
                  ],
                ),
                const SizedBox(height: AppSpace.xs),
                Text(c.id, style: AppTypography.mono(palette.textSecondary)),
                const SizedBox(height: AppSpace.s),
                Text(c.description, style: textTheme.bodyMedium),
                const SizedBox(height: AppSpace.m),
                ExplanationPanel(explanation: c.explanation),
                const SizedBox(height: AppSpace.m),
                Wrap(
                  spacing: AppSpace.s,
                  runSpacing: AppSpace.s,
                  children: [
                    OutlinedButton(
                      onPressed: () => ref
                          .read(mockAppProvider.notifier)
                          .updateClaimStatus(c.id, ClaimStatus.inReview),
                      child: const Text(AppStrings.setInReviewAction),
                    ),
                    FilledButton(
                      onPressed: () => ref
                          .read(mockAppProvider.notifier)
                          .updateClaimStatus(
                            c.id,
                            ClaimStatus.approvedByManufacturer,
                          ),
                      child: const Text(AppStrings.approveClaimAction),
                    ),
                    OutlinedButton(
                      style: OutlinedButton.styleFrom(
                        foregroundColor: palette.danger,
                      ),
                      onPressed: () => ref
                          .read(mockAppProvider.notifier)
                          .updateClaimStatus(
                            c.id,
                            ClaimStatus.declinedByManufacturer,
                          ),
                      child: const Text(AppStrings.declineClaimAction),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpace.m),
        ],
      ],
    );
  }
}

class _ManufacturerAuthTab extends ConsumerWidget {
  const _ManufacturerAuthTab();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final auths = ref.watch(mockAppProvider).authorisations;
    final palette = context.palette;
    final textTheme = Theme.of(context).textTheme;

    return ListView(
      padding: const EdgeInsets.all(AppSpace.l),
      children: [
        for (final a in auths) ...[
          Container(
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
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(a.retailerName, style: textTheme.titleMedium),
                    ),
                    StatusChip(
                      status: switch (a.status) {
                        AuthorisationStatus.approved => TrustStatus.active,
                        AuthorisationStatus.requested ||
                        AuthorisationStatus.invited =>
                          TrustStatus.inReview,
                        _ => TrustStatus.declined,
                      },
                    ),
                  ],
                ),
                const SizedBox(height: AppSpace.xs),
                Text(
                  '${a.manufacturerName} • ${a.categories.join(', ')}',
                  style: AppTypography.mono(palette.textSecondary),
                ),
                const SizedBox(height: AppSpace.m),
                Wrap(
                  spacing: AppSpace.s,
                  runSpacing: AppSpace.s,
                  children: [
                    FilledButton(
                      onPressed: () => ref
                          .read(mockAppProvider.notifier)
                          .decideAuthorisation(
                            a.id,
                            AuthorisationStatus.approved,
                          ),
                      child: const Text(AppStrings.approveAction),
                    ),
                    OutlinedButton(
                      onPressed: () => ref
                          .read(mockAppProvider.notifier)
                          .decideAuthorisation(
                            a.id,
                            AuthorisationStatus.rejected,
                          ),
                      child: const Text(AppStrings.rejectAction),
                    ),
                    OutlinedButton(
                      style: OutlinedButton.styleFrom(
                        foregroundColor: palette.danger,
                      ),
                      onPressed: () => ref
                          .read(mockAppProvider.notifier)
                          .decideAuthorisation(
                            a.id,
                            AuthorisationStatus.revoked,
                          ),
                      child: const Text(AppStrings.revokeAction),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpace.m),
        ],
      ],
    );
  }
}

class _CatalogueTab extends StatelessWidget {
  const _CatalogueTab();

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final textTheme = Theme.of(context).textTheme;
    return ListView(
      padding: const EdgeInsets.all(AppSpace.l),
      children: [
        Text(AppStrings.productsHeading, style: textTheme.titleMedium),
        const SizedBox(height: AppSpace.s),
        for (final p in MockDataset.products) ...[
          Container(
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
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('${p.brand} ${p.model}', style: textTheme.titleMedium),
                const SizedBox(height: AppSpace.xs),
                Text(
                  '${p.defaultWarrantyMonths} months • Format: ${p.serialFormat}',
                  style: AppTypography.mono(palette.textSecondary),
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpace.s),
        ],
        const SizedBox(height: AppSpace.l),
        Text(AppStrings.plansHeading, style: textTheme.titleMedium),
        const SizedBox(height: AppSpace.s),
        for (final plan in MockDataset.plans) ...[
          Container(
            padding: const EdgeInsets.all(AppSpace.l),
            decoration: BoxDecoration(
              color: palette.surface,
              borderRadius: BorderRadius.circular(AppRadius.card),
              border: Border.all(
                color: palette.border,
                width: AppSizes.borderWidth,
              ),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Text(plan.name, style: textTheme.labelLarge),
                ),
                Text(
                  '+${plan.addMonths}m • ${Formatters.formatPaise(plan.pricePaise)}',
                  style: AppTypography.mono(palette.primary),
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpace.s),
        ],
      ],
    );
  }
}
