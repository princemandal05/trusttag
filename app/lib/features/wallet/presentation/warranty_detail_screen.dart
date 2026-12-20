import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/strings.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/tokens.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/status_chip.dart';
import '../../../core/widgets/verification_badge.dart';
import '../../../data/mock/mock_dataset.dart';
import '../../../data/mock/mock_state.dart';
import '../../../data/models/trusttag_models.dart';

/// Detailed view of one warranty with documents, QR preview, renewal, and terms.
class WarrantyDetailScreen extends ConsumerWidget {
  const WarrantyDetailScreen({
    super.key,
    required this.warrantyId,
  });

  final String warrantyId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(mockAppProvider);
    final warranty = state.warranties.firstWhere(
      (w) => w.id == warrantyId,
      orElse: () => state.warranties.first,
    );
    final policy = MockDataset.policyById(warranty.policyId);
    final eligiblePlans = MockDataset.plans
        .where((p) => p.category == warranty.category)
        .toList();
    final palette = context.palette;
    final textTheme = Theme.of(context).textTheme;
    final daysLeft = Formatters.daysUntil(warranty.expiresOn, mockNowUtc);
    final chipStatus =
        warranty.status == StoredWarrantyStatus.expired || daysLeft < 0
            ? TrustStatus.expired
            : (daysLeft <= 30 ? TrustStatus.expiringSoon : TrustStatus.active);

    return Scaffold(
      appBar: AppBar(title: Text(warranty.model)),
      body: Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: AppSizes.contentMaxWidth),
          child: ListView(
            padding: const EdgeInsets.all(AppSpace.l),
            children: [
              Wrap(
                spacing: AppSpace.s,
                runSpacing: AppSpace.s,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  StatusChip(status: chipStatus, daysRemaining: daysLeft),
                  VerificationBadge(level: warranty.verificationLevel),
                ],
              ),
              const SizedBox(height: AppSpace.m),
              _DetailCard(
                title: AppStrings.sectionKeyFacts,
                children: [
                  _FactRow(AppStrings.labelWarrantyId, warranty.id, mono: true),
                  _FactRow(
                    AppStrings.labelSerial,
                    warranty.serialDisplay,
                    mono: true,
                  ),
                  _FactRow(AppStrings.labelRetailer, warranty.retailerName),
                  _FactRow(
                    AppStrings.labelPurchased,
                    Formatters.formatIndiaDate(warranty.purchaseOn),
                  ),
                  _FactRow(
                    AppStrings.labelExpires,
                    Formatters.formatIndiaDate(warranty.expiresOn),
                  ),
                  _FactRow(
                    AppStrings.labelWarrantyTerm,
                    '${warranty.warrantyMonths} months',
                  ),
                  _FactRow(AppStrings.labelQrToken, warranty.qrToken, mono: true),
                ],
              ),
              const SizedBox(height: AppSpace.m),
              _DetailCard(
                title: AppStrings.sectionDocuments,
                children: [
                  Wrap(
                    spacing: AppSpace.s,
                    runSpacing: AppSpace.s,
                    children: [
                      OutlinedButton.icon(
                        onPressed: () {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text('Invoice preview (demo mode).'),
                            ),
                          );
                        },
                        icon: const Icon(
                          Icons.receipt_long_outlined,
                          size: AppSizes.iconDense,
                        ),
                        label: const Text(AppStrings.docInvoice),
                      ),
                      OutlinedButton.icon(
                        onPressed: () {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text('PDF warranty card generated (demo).'),
                            ),
                          );
                        },
                        icon: const Icon(
                          Icons.picture_as_pdf_outlined,
                          size: AppSizes.iconDense,
                        ),
                        label: const Text(AppStrings.docPdfCard),
                      ),
                      FilledButton.icon(
                        onPressed: () => _showQrDialog(context, warranty, chipStatus, daysLeft),
                        icon: const Icon(
                          Icons.qr_code_2_outlined,
                          size: AppSizes.iconDense,
                        ),
                        label: const Text(AppStrings.docQrVerify),
                      ),
                    ],
                  ),
                ],
              ),
              if (eligiblePlans.isNotEmpty) ...[
                const SizedBox(height: AppSpace.m),
                _DetailCard(
                  title: AppStrings.sectionRenewals,
                  children: [
                    for (final plan in eligiblePlans) ...[
                      Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(plan.name, style: textTheme.labelLarge),
                                Text(
                                  '+${plan.addMonths} months • ${Formatters.formatPaise(plan.pricePaise)}',
                                  style: textTheme.bodySmall,
                                ),
                              ],
                            ),
                          ),
                          OutlinedButton(
                            onPressed: () {
                              ref.read(mockAppProvider.notifier).renewWarranty(
                                    warrantyId: warranty.id,
                                    plan: plan,
                                  );
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(
                                  content: Text(AppStrings.renewSuccessMessage),
                                ),
                              );
                            },
                            child: const Text(AppStrings.renewAction),
                          ),
                        ],
                      ),
                      const SizedBox(height: AppSpace.s),
                    ],
                  ],
                ),
              ],
              if (policy != null) ...[
                const SizedBox(height: AppSpace.m),
                _DetailCard(
                  title: AppStrings.sectionCoverage,
                  children: [
                    for (final clause in policy.clauses)
                      Padding(
                        padding: const EdgeInsets.only(bottom: AppSpace.s),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '${clause.id} • ${clause.heading}',
                              style: AppTypography.mono(
                                clause.isExclusion
                                    ? palette.danger
                                    : palette.primary,
                              ),
                            ),
                            const SizedBox(height: AppSpace.xs),
                            Text(clause.text, style: textTheme.bodyMedium),
                          ],
                        ),
                      ),
                  ],
                ),
              ],
              const SizedBox(height: AppSpace.m),
              _DetailCard(
                title: AppStrings.sectionHistory,
                children: [
                  for (final event in warranty.history)
                    Padding(
                      padding: const EdgeInsets.only(bottom: AppSpace.s),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            Formatters.formatTimeIst(event.at),
                            style: textTheme.bodySmall,
                          ),
                          const SizedBox(width: AppSpace.m),
                          Expanded(
                            child: Text(
                              '${event.type}: ${event.detail}',
                              style: textTheme.bodyMedium,
                            ),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _showQrDialog(
    BuildContext context,
    WarrantyRecord warranty,
    TrustStatus status,
    int daysLeft,
  ) {
    final palette = context.palette;
    showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text(AppStrings.qrVerifyHeading),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                padding: const EdgeInsets.all(AppSpace.l),
                decoration: BoxDecoration(
                  color: palette.background,
                  borderRadius: BorderRadius.circular(AppRadius.card),
                  border: Border.all(
                    color: palette.border,
                    width: AppSizes.borderWidth,
                  ),
                ),
                child: Column(
                  children: [
                    Icon(
                      Icons.qr_code_2,
                      size: AppSpace.xxxxl,
                      color: palette.primary,
                    ),
                    const SizedBox(height: AppSpace.xs),
                    Text(
                      warranty.qrToken,
                      style: AppTypography.mono(palette.textPrimary),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: AppSpace.m),
            _FactRow('Brand', warranty.brand),
            _FactRow('Product', warranty.model),
            _FactRow(
              AppStrings.labelExpires,
              Formatters.formatIndiaDate(warranty.expiresOn),
            ),
            const SizedBox(height: AppSpace.s),
            StatusChip(status: status, daysRemaining: daysLeft),
            const SizedBox(height: AppSpace.s),
            Text(
              AppStrings.qrVerifyPrivacyNote,
              style: Theme.of(dialogContext).textTheme.bodySmall,
            ),
          ],
        ),
        actions: [
          OutlinedButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text(AppStrings.close),
          ),
        ],
      ),
    );
  }
}

class _DetailCard extends StatelessWidget {
  const _DetailCard({required this.title, required this.children});

  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Container(
      width: double.infinity,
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
          Text(title, style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: AppSpace.m),
          ...children,
        ],
      ),
    );
  }
}

class _FactRow extends StatelessWidget {
  const _FactRow(this.label, this.value, {this.mono = false});

  final String label;
  final String value;
  final bool mono;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final textTheme = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpace.s),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: AppSizes.skeletonTitleWidth,
            child: Text(label, style: textTheme.bodySmall),
          ),
          Expanded(
            child: Text(
              value,
              style: mono
                  ? AppTypography.mono(palette.textPrimary)
                  : textTheme.bodyMedium?.copyWith(color: palette.textPrimary),
            ),
          ),
        ],
      ),
    );
  }
}
