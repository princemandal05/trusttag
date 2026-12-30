import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/router/page_transitions.dart';
import '../../../core/shell/business_shell.dart';
import '../../../core/strings.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/tokens.dart';
import '../../../core/widgets/empty_state.dart';
import '../../../core/widgets/status_chip.dart';
import '../../../core/widgets/warranty_card.dart';
import '../../../core/widgets/workflow_timeline.dart';
import '../../../data/mock/mock_dataset.dart';
import '../../../data/mock/mock_state.dart';
import '../../../data/models/trusttag_models.dart';
import '../../wallet/presentation/warranty_detail_screen.dart';

/// Retailer desktop/adaptive console: Issue warranties, view issued, manage auth.
class RetailerConsole extends StatelessWidget {
  const RetailerConsole({super.key});

  @override
  Widget build(BuildContext context) {
    return const RoleAdaptiveShell(
      title: AppStrings.retailerHomeTitle,
      accountLabel: 'Metro Electronics • Verified',
      destinations: [
        ShellDestination(
          label: AppStrings.navIssue,
          icon: Icons.add_box_outlined,
          selectedIcon: Icons.add_box,
          body: _IssueWarrantyTab(),
        ),
        ShellDestination(
          label: AppStrings.navWallet,
          icon: Icons.inventory_2_outlined,
          selectedIcon: Icons.inventory_2,
          body: _IssuedListTab(),
        ),
        ShellDestination(
          label: AppStrings.navAuthorisations,
          icon: Icons.verified_outlined,
          selectedIcon: Icons.verified,
          body: _RetailerAuthTab(),
        ),
      ],
    );
  }
}

class _IssueWarrantyTab extends ConsumerStatefulWidget {
  const _IssueWarrantyTab();

  @override
  ConsumerState<_IssueWarrantyTab> createState() => _IssueWarrantyTabState();
}

class _IssueWarrantyTabState extends ConsumerState<_IssueWarrantyTab> {
  final _phoneController = TextEditingController(text: '9000000002');
  final _serialController = TextEditingController(text: 'AS-654321');
  final _dateController = TextEditingController(text: '2026-12-20');
  String? _selectedProductId;
  WorkflowRun? _lastRun;

  @override
  void dispose() {
    _phoneController.dispose();
    _serialController.dispose();
    _dateController.dispose();
    super.dispose();
  }

  Future<void> _issue(ProductRecord product) async {
    final messenger = ScaffoldMessenger.of(context);
    try {
      final run = await ref.read(mockAppProvider.notifier).issueWarrantyLive(
            customerPhone: _phoneController.text.trim(),
            product: product,
            rawSerial: _serialController.text.trim(),
            purchaseOn: _dateController.text.trim(),
          );
      if (!mounted) return;
      setState(() => _lastRun = run);
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            run.outcome == 'success'
                ? 'Warranty issued for ${product.brand} ${product.model}.'
                : 'Issuance blocked — see workflow trace below.',
          ),
        ),
      );
    } on Object catch (err) {
      if (!mounted) return;
      messenger.showSnackBar(
        SnackBar(content: Text('Could not issue warranty: $err')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(mockAppProvider);
    final products = state.products;
    if (products.isEmpty) {
      return const Padding(
        padding: EdgeInsets.all(AppSpace.l),
        child: EmptyState(
          icon: Icons.inventory_2_outlined,
          title: AppStrings.noProductsTitle,
          message: AppStrings.noProductsBody,
        ),
      );
    }
    final product = state.productsById[_selectedProductId] ?? products.first;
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
            Container(
              padding: const EdgeInsets.all(AppSpace.l),
              decoration: AppDecorations.card(palette),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(AppStrings.issueWarrantyTitle, style: textTheme.titleMedium),
                  const SizedBox(height: AppSpace.m),
                  TextField(
                    controller: _phoneController,
                    keyboardType: TextInputType.phone,
                    decoration: const InputDecoration(
                      labelText: AppStrings.customerPhoneLabel,
                      prefixText: '+91 ',
                    ),
                  ),
                  const SizedBox(height: AppSpace.m),
                  DropdownButtonFormField<String>(
                    initialValue: product.productId,
                    isExpanded: true,
                    decoration: const InputDecoration(
                      labelText: AppStrings.productLabel,
                    ),
                    items: [
                      for (final p in products)
                        DropdownMenuItem(
                          value: p.productId,
                          child: Text(
                            '${p.brand} ${p.model} (${p.category})',
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                    ],
                    onChanged: (id) {
                      final next = ref.read(mockAppProvider).productsById[id];
                      if (next == null) return;
                      setState(() {
                        _selectedProductId = next.productId;
                        _serialController.text = next.serialHint;
                      });
                    },
                  ),
                  const SizedBox(height: AppSpace.m),
                  TextField(
                    controller: _serialController,
                    decoration: InputDecoration(
                      labelText: AppStrings.serialNumberLabel,
                      helperText: 'Example format: ${product.serialHint}',
                    ),
                  ),
                  const SizedBox(height: AppSpace.m),
                  TextField(
                    controller: _dateController,
                    decoration: const InputDecoration(
                      labelText: AppStrings.purchaseDateLabel,
                    ),
                  ),
                  const SizedBox(height: AppSpace.l),
                  FilledButton.icon(
                    onPressed: () => _issue(product),
                    icon: const Icon(Icons.bolt, size: AppSizes.iconDense),
                    label: const Text(AppStrings.issueWarrantyAction),
                  ),
                ],
              ),
            ),
            if (_lastRun != null) ...[
              const SizedBox(height: AppSpace.l),
              Text(AppStrings.workflowResultHeading, style: textTheme.titleMedium),
              const SizedBox(height: AppSpace.s),
              WorkflowTimeline(run: _lastRun!),
            ],
          ],
        ),
      ),
    );
  }
}

class _IssuedListTab extends ConsumerWidget {
  const _IssuedListTab();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final warranties = ref.watch(mockAppProvider).warranties;
    final isDesktop =
        MediaQuery.sizeOf(context).width >= AppSizes.compactBreakpoint;
    final padding = isDesktop ? AppSpace.xxl : AppSpace.l;

    return Align(
      alignment: Alignment.topCenter,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: AppSizes.contentMaxWidth),
        child: CustomScrollView(
          slivers: [
            SliverPadding(
              padding: EdgeInsets.fromLTRB(padding, padding, padding, AppSpace.m),
              sliver: SliverToBoxAdapter(
                child: Text(
                  AppStrings.recentIssuedHeading,
                  style: Theme.of(context).textTheme.titleMedium,
                ),
              ),
            ),
            if (warranties.isEmpty)
              SliverPadding(
                padding: EdgeInsets.fromLTRB(padding, 0, padding, padding),
                sliver: const SliverToBoxAdapter(
                  child: EmptyState(
                    icon: Icons.inventory_2_outlined,
                    title: AppStrings.noIssuedTitle,
                    message: AppStrings.noIssuedBody,
                  ),
                ),
              )
            else
              SliverPadding(
                padding: EdgeInsets.fromLTRB(padding, 0, padding, padding),
              sliver: SliverLayoutBuilder(
                builder: (context, constraints) {
                  final width = constraints.crossAxisExtent;
                  final int columns = width >= AppSizes.threeColBreakpoint
                      ? 3
                      : (width >= AppSizes.twoColBreakpoint ? 2 : 1);

                  if (columns == 1) {
                    return SliverList.separated(
                      itemCount: warranties.length,
                      addAutomaticKeepAlives: false,
                      separatorBuilder: (_, _) =>
                          const SizedBox(height: AppSpace.l),
                      itemBuilder: (context, index) {
                        final w = warranties[index];
                        return WarrantyCard(
                          warranty: w,
                          now: mockNowUtc,
                          onTap: () {
                            Navigator.of(context).push(
                              TrustTagPageRoute<void>(
                                builder: (_) =>
                                    WarrantyDetailScreen(warrantyId: w.id),
                              ),
                            );
                          },
                        );
                      },
                    );
                  }

                  return SliverGrid.builder(
                    itemCount: warranties.length,
                    addAutomaticKeepAlives: false,
                    gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: columns,
                      crossAxisSpacing: AppSpace.l,
                      mainAxisSpacing: AppSpace.l,
                      mainAxisExtent: AppSizes.cardGridExtent,
                    ),
                    itemBuilder: (context, index) {
                      final w = warranties[index];
                      return WarrantyCard(
                        warranty: w,
                        now: mockNowUtc,
                        onTap: () {
                          Navigator.of(context).push(
                            TrustTagPageRoute<void>(
                              builder: (_) =>
                                  WarrantyDetailScreen(warrantyId: w.id),
                            ),
                          );
                        },
                      );
                    },
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _RetailerAuthTab extends ConsumerWidget {
  const _RetailerAuthTab();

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
        Row(
          children: [
            Expanded(
              child: Text(
                AppStrings.navAuthorisations,
                style: textTheme.titleMedium,
              ),
            ),
            OutlinedButton(
              onPressed: () => _openRequestAuthDialog(context, ref),
              child: const Text(AppStrings.requestAuthAction),
            ),
          ],
        ),
        const SizedBox(height: AppSpace.m),
        if (auths.isEmpty)
          EmptyState(
            icon: Icons.verified_outlined,
            title: AppStrings.noAuthsTitle,
            message: AppStrings.noAuthsBody,
            actionLabel: AppStrings.requestAuthAction,
            onAction: () => _openRequestAuthDialog(context, ref),
          )
        else
          for (final a in auths) ...[
          Container(
            padding: const EdgeInsets.all(AppSpace.l),
            decoration: AppDecorations.card(palette),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(a.manufacturerName, style: textTheme.titleMedium),
                      Text(
                        '${a.retailerName} â€¢ ${a.categories.join(', ')}',
                        style: AppTypography.mono(palette.textSecondary),
                      ),
                    ],
                  ),
                ),
                StatusChip(
                  status: switch (a.status) {
                    AuthorisationStatus.approved => TrustStatus.active,
                    AuthorisationStatus.requested ||
                    AuthorisationStatus.invited =>
                      TrustStatus.inReview,
                    AuthorisationStatus.rejected ||
                    AuthorisationStatus.revoked =>
                      TrustStatus.declined,
                  },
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

  void _openRequestAuthDialog(BuildContext context, WidgetRef ref) {
    String selectedMfg = 'mfgV';
    String selectedCategory = 'refrigerator';
    showDialog<void>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: const Text(AppStrings.requestAuthAction),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              DropdownButtonFormField<String>(
                initialValue: selectedMfg,
                decoration: const InputDecoration(labelText: 'Manufacturer'),
                items: const [
                  DropdownMenuItem(value: 'mfgA', child: Text('Aster')),
                  DropdownMenuItem(value: 'mfgV', child: Text('Volta')),
                  DropdownMenuItem(value: 'mfgL', child: Text('Lumen')),
                ],
                onChanged: (v) {
                  if (v != null) setDialogState(() => selectedMfg = v);
                },
              ),
              const SizedBox(height: AppSpace.s),
              DropdownButtonFormField<String>(
                initialValue: selectedCategory,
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
                  if (v != null) setDialogState(() => selectedCategory = v);
                },
              ),
            ],
          ),
          actions: [
            OutlinedButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: const Text(AppStrings.cancel),
            ),
            FilledButton(
              onPressed: () {
                final mfgName = switch (selectedMfg) {
                  'mfgA' => 'Aster',
                  'mfgL' => 'Lumen',
                  _ => 'Volta',
                };
                ref.read(mockAppProvider.notifier).requestAuthorisation(
                      manufacturerId: selectedMfg,
                      manufacturerName: mfgName,
                      categories: [selectedCategory],
                    );
                Navigator.of(dialogContext).pop();
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text(
                      'Requested $mfgName authorisation for $selectedCategory.',
                    ),
                  ),
                );
              },
              child: const Text(AppStrings.requestAuthAction),
            ),
          ],
        ),
      ),
    );
  }
}
