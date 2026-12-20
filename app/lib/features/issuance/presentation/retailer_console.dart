import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/shell/business_shell.dart';
import '../../../core/strings.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/tokens.dart';
import '../../../core/widgets/status_chip.dart';
import '../../../core/widgets/warranty_card.dart';
import '../../../core/widgets/workflow_timeline.dart';
import '../../../data/mock/mock_dataset.dart';
import '../../../data/mock/mock_state.dart';
import '../../../data/models/trusttag_models.dart';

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
  ProductRecord _product = MockDataset.products.first;
  WorkflowRun? _lastRun;

  @override
  void dispose() {
    _phoneController.dispose();
    _serialController.dispose();
    _dateController.dispose();
    super.dispose();
  }

  void _issue() {
    final run = ref.read(mockAppProvider.notifier).issueWarranty(
          customerPhone: _phoneController.text.trim(),
          product: _product,
          rawSerial: _serialController.text.trim(),
          purchaseOn: _dateController.text.trim(),
        );
    setState(() => _lastRun = run);
  }

  @override
  Widget build(BuildContext context) {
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
                    initialValue: _product.productId,
                    decoration: const InputDecoration(
                      labelText: AppStrings.productLabel,
                    ),
                    items: [
                      for (final p in MockDataset.products)
                        DropdownMenuItem(
                          value: p.productId,
                          child: Text('${p.brand} ${p.model} (${p.category})'),
                        ),
                    ],
                    onChanged: (id) {
                      final next = MockDataset.products
                          .firstWhere((p) => p.productId == id);
                      setState(() {
                        _product = next;
                        _serialController.text = next.serialHint;
                      });
                    },
                  ),
                  const SizedBox(height: AppSpace.m),
                  TextField(
                    controller: _serialController,
                    decoration: InputDecoration(
                      labelText: AppStrings.serialNumberLabel,
                      helperText: 'Example format: ${_product.serialHint}',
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
                    onPressed: _issue,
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
    return ListView(
      padding: const EdgeInsets.all(AppSpace.l),
      children: [
        Text(
          AppStrings.recentIssuedHeading,
          style: Theme.of(context).textTheme.titleMedium,
        ),
        const SizedBox(height: AppSpace.m),
        for (final w in warranties) ...[
          WarrantyCard(warranty: w, now: mockNowUtc, onTap: () {}),
          const SizedBox(height: AppSpace.m),
        ],
      ],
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

    return ListView(
      padding: const EdgeInsets.all(AppSpace.l),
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
              onPressed: () {
                ref.read(mockAppProvider.notifier).requestAuthorisation(
                      manufacturerId: 'mfgV',
                      manufacturerName: 'Volta',
                      categories: const ['refrigerator'],
                    );
              },
              child: const Text(AppStrings.requestAuthAction),
            ),
          ],
        ),
        const SizedBox(height: AppSpace.m),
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
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(a.manufacturerName, style: textTheme.titleMedium),
                      Text(
                        '${a.retailerName} • ${a.categories.join(', ')}',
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
    );
  }
}
