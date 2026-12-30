import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/strings.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/tokens.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/glass_surface.dart';
import '../../../core/widgets/status_chip.dart';
import '../../../core/widgets/verification_badge.dart';
import '../../../data/mock/mock_dataset.dart';
import '../../../data/mock/mock_state.dart';
import '../../../data/models/trusttag_models.dart';

/// Digital warranty certificate detail screen with pass header, QR, and renewal.
class WarrantyDetailScreen extends ConsumerWidget {
  const WarrantyDetailScreen({
    super.key,
    required this.warrantyId,
  });

  final String warrantyId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(mockAppProvider);
    final warranty = state.warrantiesById[warrantyId] ?? state.warranties.first;
    final policy = MockDataset.policyById(warranty.policyId);
    final eligiblePlans = state.plansByCategory[warranty.category] ?? const [];
    final palette = context.palette;
    final textTheme = Theme.of(context).textTheme;
    final daysLeft = Formatters.daysUntil(warranty.expiresOn, mockNowUtc);
    final chipStatus =
        warranty.status == StoredWarrantyStatus.expired || daysLeft < 0
            ? TrustStatus.expired
            : (daysLeft <= 30 ? TrustStatus.expiringSoon : TrustStatus.active);

    return Scaffold(
      appBar: AppBar(title: Text(warranty.brand)),
      body: Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: AppSizes.contentMaxWidth),
          child: ListView(
            padding: const EdgeInsets.all(AppSpace.l),
            children: [
              _CertificateHeroCard(
                warranty: warranty,
                palette: palette,
                status: chipStatus,
                daysLeft: daysLeft,
                onShowQr: () =>
                    _showQrDialog(context, warranty, chipStatus, daysLeft),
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
                  _FactRow(
                    AppStrings.labelQrToken,
                    warranty.qrToken,
                    mono: true,
                  ),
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
                        onPressed: () => _showInvoiceDialog(context, warranty),
                        icon: const Icon(
                          Icons.receipt_long_outlined,
                          size: AppSizes.iconDense,
                        ),
                        label: const Text(AppStrings.docInvoice),
                      ),
                      OutlinedButton.icon(
                        onPressed: () => _showPdfCardDialog(
                          context,
                          warranty,
                          chipStatus,
                          daysLeft,
                        ),
                        icon: const Icon(
                          Icons.picture_as_pdf_outlined,
                          size: AppSizes.iconDense,
                        ),
                        label: const Text(AppStrings.docPdfCard),
                      ),
                      if (warranty.verificationLevel ==
                          VerificationLevel.customerUploaded)
                        OutlinedButton.icon(
                          style: OutlinedButton.styleFrom(
                            foregroundColor: palette.danger,
                          ),
                          onPressed: () {
                            ref
                                .read(mockAppProvider.notifier)
                                .deleteWarranty(warranty.id);
                            Navigator.of(context).pop();
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                content: Text(
                                  AppStrings.warrantyRemovedMessage,
                                ),
                              ),
                            );
                          },
                          icon: const Icon(
                            Icons.delete_outline,
                            size: AppSizes.iconDense,
                          ),
                          label: const Text(AppStrings.deleteWarrantyAction),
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
                      Container(
                        margin: const EdgeInsets.only(bottom: AppSpace.s),
                        padding: const EdgeInsets.all(AppSpace.m),
                        decoration: BoxDecoration(
                          color: palette.surfaceMuted,
                          borderRadius: BorderRadius.circular(AppRadius.input),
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
                                  Text(plan.name, style: textTheme.labelLarge),
                                  Text(
                                    '+${plan.addMonths} months • ${Formatters.formatPaise(plan.pricePaise)}',
                                    style: textTheme.bodySmall,
                                  ),
                                ],
                              ),
                            ),
                            FilledButton(
                              onPressed: () async {
                                final messenger = ScaffoldMessenger.of(context);
                                try {
                                  await ref
                                      .read(mockAppProvider.notifier)
                                      .renewWarrantyLive(
                                        warrantyId: warranty.id,
                                        plan: plan,
                                      );
                                  if (!context.mounted) return;
                                  messenger.showSnackBar(
                                    const SnackBar(
                                      content: Text(
                                        AppStrings.renewSuccessMessage,
                                      ),
                                    ),
                                  );
                                } on Object catch (err) {
                                  if (!context.mounted) return;
                                  messenger.showSnackBar(
                                    SnackBar(
                                      content: Text('Renewal failed: $err'),
                                    ),
                                  );
                                }
                              },
                              child: const Text(AppStrings.renewAction),
                            ),
                          ],
                        ),
                      ),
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
                  color: palette.surfaceMuted,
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
          FilledButton.icon(
            onPressed: () async {
              await Clipboard.setData(ClipboardData(text: warranty.qrToken));
              if (!dialogContext.mounted) return;
              Navigator.of(dialogContext).pop();
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text(AppStrings.copiedMessage)),
              );
            },
            icon: const Icon(Icons.copy_rounded, size: AppSizes.iconDense),
            label: const Text(AppStrings.copyAction),
          ),
          OutlinedButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text(AppStrings.close),
          ),
        ],
      ),
    );
  }

  void _showInvoiceDialog(BuildContext context, WarrantyRecord warranty) {
    final invoiceNo = 'INV-${warranty.id.toUpperCase()}';
    showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text(AppStrings.invoicePreviewTitle),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _FactRow('Invoice no.', invoiceNo, mono: true),
            _FactRow('Seller', warranty.retailerName),
            _FactRow('Product', '${warranty.brand} ${warranty.model}'),
            _FactRow(AppStrings.labelSerial, warranty.serialDisplay, mono: true),
            _FactRow(
              AppStrings.labelPurchased,
              Formatters.formatIndiaDate(warranty.purchaseOn),
            ),
            _FactRow(
              AppStrings.labelWarrantyTerm,
              '${warranty.warrantyMonths} months',
            ),
            _FactRow('Verification', warranty.verificationLevel.name),
          ],
        ),
        actions: [
          FilledButton.icon(
            onPressed: () async {
              await Clipboard.setData(ClipboardData(text: invoiceNo));
              if (!dialogContext.mounted) return;
              Navigator.of(dialogContext).pop();
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text(AppStrings.copiedMessage)),
              );
            },
            icon: const Icon(Icons.copy_rounded, size: AppSizes.iconDense),
            label: const Text(AppStrings.copyAction),
          ),
          OutlinedButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text(AppStrings.close),
          ),
        ],
      ),
    );
  }

  void _showPdfCardDialog(
    BuildContext context,
    WarrantyRecord warranty,
    TrustStatus status,
    int daysLeft,
  ) {
    final summary =
        'TrustTag Warranty Card\n${warranty.brand} ${warranty.model}\nSerial: ${warranty.serialDisplay}\nExpires: ${Formatters.formatIndiaDate(warranty.expiresOn)}\nQR Token: ${warranty.qrToken}';
    showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text(AppStrings.pdfCardPreviewTitle),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _FactRow('Brand', warranty.brand),
            _FactRow('Model', warranty.model),
            _FactRow(AppStrings.labelSerial, warranty.serialDisplay, mono: true),
            _FactRow(
              AppStrings.labelExpires,
              Formatters.formatIndiaDate(warranty.expiresOn),
            ),
            _FactRow(AppStrings.labelQrToken, warranty.qrToken, mono: true),
            const SizedBox(height: AppSpace.s),
            StatusChip(status: status, daysRemaining: daysLeft),
          ],
        ),
        actions: [
          FilledButton.icon(
            onPressed: () async {
              await Clipboard.setData(ClipboardData(text: summary));
              if (!dialogContext.mounted) return;
              Navigator.of(dialogContext).pop();
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text(AppStrings.copiedMessage)),
              );
            },
            icon: const Icon(Icons.copy_rounded, size: AppSizes.iconDense),
            label: const Text(AppStrings.copyAction),
          ),
          OutlinedButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text(AppStrings.close),
          ),
        ],
      ),
    );
  }
}

class _CertificateHeroCard extends StatelessWidget {
  const _CertificateHeroCard({
    required this.warranty,
    required this.palette,
    required this.status,
    required this.daysLeft,
    required this.onShowQr,
  });

  final WarrantyRecord warranty;
  final AppPalette palette;
  final TrustStatus status;
  final int daysLeft;
  final VoidCallback onShowQr;

  @override
  Widget build(BuildContext context) {
    final initial = warranty.brand.isNotEmpty
        ? warranty.brand.substring(0, 1).toUpperCase()
        : 'T';
    return HeroBackdrop(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              GlassSurface(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpace.m,
                  vertical: AppSpace.s,
                ),
                borderRadius: AppRadius.input,
                child: Text(
                  initial,
                  style: AppTypography.title(AppColors.onPrimary),
                ),
              ),
              const SizedBox(width: AppSpace.m),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      warranty.model,
                      style: AppTypography.heading(AppColors.onPrimary),
                    ),
                    Text(
                      '${warranty.brand} • ${warranty.retailerName}',
                      style: AppTypography.bodySmall(palette.heroSubtext),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpace.m),
          Wrap(
            spacing: AppSpace.s,
            runSpacing: AppSpace.s,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              StatusChip(status: status, daysRemaining: daysLeft),
              VerificationBadge(level: warranty.verificationLevel),
            ],
          ),
          const SizedBox(height: AppSpace.l),
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      AppStrings.labelExpires,
                      style: AppTypography.caption(palette.heroSubtext),
                    ),
                    Text(
                      Formatters.formatIndiaDate(warranty.expiresOn),
                      style: AppTypography.title(AppColors.onPrimary),
                    ),
                  ],
                ),
              ),
              FilledButton.icon(
                onPressed: onShowQr,
                style: FilledButton.styleFrom(
                  backgroundColor: AppColors.surface,
                  foregroundColor: AppColors.primaryDeep,
                ),
                icon: const Icon(Icons.qr_code_2, size: AppSizes.iconDense),
                label: const Text('QR pass'),
              ),
            ],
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
      decoration: AppDecorations.card(palette),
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
      child: LayoutBuilder(
        builder: (context, constraints) {
          final isNarrow = constraints.maxWidth < AppSizes.dialogMaxWidth;
          final labelWidget = Text(label, style: textTheme.bodySmall);
          final valueWidget = Text(
            value,
            style: mono
                ? AppTypography.mono(palette.textPrimary)
                : textTheme.bodyMedium?.copyWith(color: palette.textPrimary),
          );
          if (isNarrow) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                labelWidget,
                const SizedBox(height: AppSpace.xs),
                valueWidget,
              ],
            );
          }
          return Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(
                width: AppSizes.skeletonTitleWidth,
                child: labelWidget,
              ),
              Expanded(child: valueWidget),
            ],
          );
        },
      ),
    );
  }
}
