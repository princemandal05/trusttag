import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/shell/business_shell.dart';
import '../../../core/strings.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/tokens.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/empty_state.dart';
import '../../../core/widgets/explanation_panel.dart';
import '../../../core/widgets/status_chip.dart';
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
    final isDesktop =
        MediaQuery.sizeOf(context).width >= AppSizes.compactBreakpoint;
    final padding = isDesktop ? AppSpace.xxl : AppSpace.l;

    return Align(
      alignment: Alignment.topCenter,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: AppSizes.contentMaxWidth),
        child: ListView(
          padding: EdgeInsets.all(padding),
          children: [
        if (claims.isEmpty)
          const EmptyState(
            icon: Icons.assignment_outlined,
            title: AppStrings.noMfgClaimsTitle,
            message: AppStrings.noMfgClaimsBody,
          )
        else
        for (final c in claims) ...[
          Container(
            padding: const EdgeInsets.all(AppSpace.l),
            decoration: AppDecorations.card(palette),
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
                      onPressed: () {
                        final messenger = ScaffoldMessenger.of(context);
                        ref
                            .read(mockAppProvider.notifier)
                            .updateClaimStatusOptimistic(
                              c.id,
                              ClaimStatus.inReview,
                              onError: (_) => messenger.showSnackBar(
                                const SnackBar(
                                  content: Text(
                                    'Update failed. Reverted claim status.',
                                  ),
                                ),
                              ),
                            );
                        messenger.showSnackBar(
                          SnackBar(
                            content: Text('Claim ${c.id} marked in review.'),
                          ),
                        );
                      },
                      child: const Text(AppStrings.setInReviewAction),
                    ),
                    FilledButton(
                      onPressed: () {
                        final messenger = ScaffoldMessenger.of(context);
                        ref
                            .read(mockAppProvider.notifier)
                            .updateClaimStatusOptimistic(
                              c.id,
                              ClaimStatus.approvedByManufacturer,
                              onError: (_) => messenger.showSnackBar(
                                const SnackBar(
                                  content: Text(
                                    'Approval failed. Reverted claim status.',
                                  ),
                                ),
                              ),
                            );
                        messenger.showSnackBar(
                          SnackBar(content: Text('Claim ${c.id} approved.')),
                        );
                      },
                      child: const Text(AppStrings.approveClaimAction),
                    ),
                    OutlinedButton(
                      style: OutlinedButton.styleFrom(
                        foregroundColor: palette.danger,
                      ),
                      onPressed: () {
                        final messenger = ScaffoldMessenger.of(context);
                        ref
                            .read(mockAppProvider.notifier)
                            .updateClaimStatusOptimistic(
                              c.id,
                              ClaimStatus.declinedByManufacturer,
                              onError: (_) => messenger.showSnackBar(
                                const SnackBar(
                                  content: Text(
                                    'Decline failed. Reverted claim status.',
                                  ),
                                ),
                              ),
                            );
                        messenger.showSnackBar(
                          SnackBar(content: Text('Claim ${c.id} declined.')),
                        );
                      },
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
        ),
      ),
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
    final isDesktop =
        MediaQuery.sizeOf(context).width >= AppSizes.compactBreakpoint;
    final padding = isDesktop ? AppSpace.xxl : AppSpace.l;

    return Align(
      alignment: Alignment.topCenter,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: AppSizes.contentMaxWidth),
        child: ListView(
          padding: EdgeInsets.all(padding),
          children: [
        if (auths.isEmpty)
          const EmptyState(
            icon: Icons.storefront_outlined,
            title: AppStrings.noAuthsTitle,
            message: AppStrings.noAuthsBody,
          )
        else
        for (final a in auths) ...[
          Container(
            padding: const EdgeInsets.all(AppSpace.l),
            decoration: AppDecorations.card(palette),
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
                      onPressed: () {
                        final messenger = ScaffoldMessenger.of(context);
                        ref
                            .read(mockAppProvider.notifier)
                            .decideAuthorisationOptimistic(
                              a.id,
                              AuthorisationStatus.approved,
                              onError: (_) => messenger.showSnackBar(
                                const SnackBar(
                                  content: Text(
                                    'Approval failed. Reverted authorisation.',
                                  ),
                                ),
                              ),
                            );
                        messenger.showSnackBar(
                          SnackBar(content: Text('${a.retailerName} approved.')),
                        );
                      },
                      child: const Text(AppStrings.approveAction),
                    ),
                    OutlinedButton(
                      onPressed: () {
                        final messenger = ScaffoldMessenger.of(context);
                        ref
                            .read(mockAppProvider.notifier)
                            .decideAuthorisationOptimistic(
                              a.id,
                              AuthorisationStatus.rejected,
                              onError: (_) => messenger.showSnackBar(
                                const SnackBar(
                                  content: Text(
                                    'Rejection failed. Reverted authorisation.',
                                  ),
                                ),
                              ),
                            );
                        messenger.showSnackBar(
                          SnackBar(content: Text('${a.retailerName} rejected.')),
                        );
                      },
                      child: const Text(AppStrings.rejectAction),
                    ),
                    OutlinedButton(
                      style: OutlinedButton.styleFrom(
                        foregroundColor: palette.danger,
                      ),
                      onPressed: () {
                        final messenger = ScaffoldMessenger.of(context);
                        ref
                            .read(mockAppProvider.notifier)
                            .decideAuthorisationOptimistic(
                              a.id,
                              AuthorisationStatus.revoked,
                              onError: (_) => messenger.showSnackBar(
                                const SnackBar(
                                  content: Text(
                                    'Revoke failed. Reverted authorisation.',
                                  ),
                                ),
                              ),
                            );
                        messenger.showSnackBar(
                          SnackBar(content: Text('${a.retailerName} revoked.')),
                        );
                      },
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
        ),
      ),
    );
  }
}

class _CatalogueTab extends ConsumerWidget {
  const _CatalogueTab();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(mockAppProvider);
    final palette = context.palette;
    final textTheme = Theme.of(context).textTheme;
    final isDesktop =
        MediaQuery.sizeOf(context).width >= AppSizes.compactBreakpoint;
    final padding = isDesktop ? AppSpace.xxl : AppSpace.l;

    return Align(
      alignment: Alignment.topCenter,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: AppSizes.contentMaxWidth),
        child: ListView(
          padding: EdgeInsets.all(padding),
          children: [
        Row(
          children: [
            Expanded(
              child: Text(
                AppStrings.productsHeading,
                style: textTheme.titleMedium,
              ),
            ),
            FilledButton.icon(
              onPressed: () => _openAddProductDialog(context, ref),
              icon: const Icon(Icons.add, size: AppSizes.iconDense),
              label: const Text(AppStrings.addProductAction),
            ),
          ],
        ),
        const SizedBox(height: AppSpace.s),
        if (state.products.isEmpty)
          EmptyState(
            icon: Icons.category_outlined,
            title: AppStrings.noProductsTitle,
            message: AppStrings.noProductsBody,
            actionLabel: AppStrings.addProductAction,
            onAction: () => _openAddProductDialog(context, ref),
          )
        else
        for (final p in state.products) ...[
          Container(
            padding: const EdgeInsets.all(AppSpace.l),
            decoration: AppDecorations.card(palette),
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
        Row(
          children: [
            Expanded(
              child: Text(AppStrings.plansHeading, style: textTheme.titleMedium),
            ),
            OutlinedButton.icon(
              onPressed: () => _openAddPlanDialog(context, ref),
              icon: const Icon(Icons.add, size: AppSizes.iconDense),
              label: const Text(AppStrings.addPlanAction),
            ),
          ],
        ),
        const SizedBox(height: AppSpace.s),
        if (state.plans.isEmpty)
          EmptyState(
            icon: Icons.autorenew_outlined,
            title: AppStrings.noPlansTitle,
            message: AppStrings.noPlansBody,
            actionLabel: AppStrings.addPlanAction,
            onAction: () => _openAddPlanDialog(context, ref),
          )
        else
        for (final plan in state.plans) ...[
          Container(
            padding: const EdgeInsets.all(AppSpace.l),
            decoration: AppDecorations.card(palette),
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
        ),
      ),
    );
  }

  void _openAddProductDialog(BuildContext context, WidgetRef ref) {
    final brandCtrl = TextEditingController(text: 'Aster');
    final modelCtrl = TextEditingController(text: 'SmartWash Pro 8kg');
    final monthsCtrl = TextEditingController(text: '24');
    final hintCtrl = TextEditingController(text: 'AS-801234');
    String category = 'washing_machine';
    showDialog<void>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: const Text(AppStrings.addProductAction),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: brandCtrl,
                  decoration: const InputDecoration(labelText: 'Brand'),
                ),
                const SizedBox(height: AppSpace.s),
                TextField(
                  controller: modelCtrl,
                  decoration: const InputDecoration(labelText: 'Model'),
                ),
                const SizedBox(height: AppSpace.s),
                DropdownButtonFormField<String>(
                  initialValue: category,
                  decoration: const InputDecoration(
                    labelText: AppStrings.labelCategory,
                  ),
                  items: const [
                    DropdownMenuItem(
                      value: 'washing_machine',
                      child: Text('Washing machine'),
                    ),
                    DropdownMenuItem(
                      value: 'television',
                      child: Text('Television'),
                    ),
                    DropdownMenuItem(value: 'laptop', child: Text('Laptop')),
                    DropdownMenuItem(
                      value: 'refrigerator',
                      child: Text('Refrigerator'),
                    ),
                  ],
                  onChanged: (v) {
                    if (v != null) setDialogState(() => category = v);
                  },
                ),
                const SizedBox(height: AppSpace.s),
                TextField(
                  controller: monthsCtrl,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                    labelText: 'Warranty months',
                  ),
                ),
                const SizedBox(height: AppSpace.s),
                TextField(
                  controller: hintCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Example serial',
                  ),
                ),
              ],
            ),
          ),
          actions: [
            OutlinedButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: const Text(AppStrings.cancel),
            ),
            FilledButton(
              onPressed: () {
                ref.read(mockAppProvider.notifier).addProduct(
                      brand: brandCtrl.text,
                      model: modelCtrl.text,
                      category: category,
                      defaultWarrantyMonths:
                          int.tryParse(monthsCtrl.text.trim()) ?? 12,
                      serialFormat: r'^[A-Z]{2}-\d{6}$',
                      serialHint: hintCtrl.text,
                    );
                Navigator.of(dialogContext).pop();
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text(
                      '${brandCtrl.text.trim()} ${modelCtrl.text.trim()} registered.',
                    ),
                  ),
                );
              },
              child: const Text(AppStrings.addProductAction),
            ),
          ],
        ),
      ),
    );
  }

  void _openAddPlanDialog(BuildContext context, WidgetRef ref) {
    final nameCtrl = TextEditingController(text: 'Aster Care+ 24 Months');
    final monthsCtrl = TextEditingController(text: '24');
    final priceCtrl = TextEditingController(text: '2499');
    String category = 'washing_machine';
    showDialog<void>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: const Text(AppStrings.addPlanAction),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: nameCtrl,
                  decoration: const InputDecoration(labelText: 'Plan name'),
                ),
                const SizedBox(height: AppSpace.s),
                DropdownButtonFormField<String>(
                  initialValue: category,
                  decoration: const InputDecoration(
                    labelText: AppStrings.labelCategory,
                  ),
                  items: const [
                    DropdownMenuItem(
                      value: 'washing_machine',
                      child: Text('Washing machine'),
                    ),
                    DropdownMenuItem(
                      value: 'television',
                      child: Text('Television'),
                    ),
                    DropdownMenuItem(value: 'laptop', child: Text('Laptop')),
                    DropdownMenuItem(
                      value: 'refrigerator',
                      child: Text('Refrigerator'),
                    ),
                  ],
                  onChanged: (v) {
                    if (v != null) setDialogState(() => category = v);
                  },
                ),
                const SizedBox(height: AppSpace.s),
                TextField(
                  controller: monthsCtrl,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(labelText: 'Add months'),
                ),
                const SizedBox(height: AppSpace.s),
                TextField(
                  controller: priceCtrl,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(labelText: 'Price (INR)'),
                ),
              ],
            ),
          ),
          actions: [
            OutlinedButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: const Text(AppStrings.cancel),
            ),
            FilledButton(
              onPressed: () {
                final rupees = int.tryParse(priceCtrl.text.trim()) ?? 999;
                ref.read(mockAppProvider.notifier).addPlan(
                      name: nameCtrl.text,
                      category: category,
                      addMonths: int.tryParse(monthsCtrl.text.trim()) ?? 12,
                      pricePaise: rupees * 100,
                    );
                Navigator.of(dialogContext).pop();
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text('${nameCtrl.text.trim()} added.')),
                );
              },
              child: const Text(AppStrings.addPlanAction),
            ),
          ],
        ),
      ),
    );
  }
}
