import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/strings.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/tokens.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/empty_state.dart';
import '../../../core/widgets/explanation_panel.dart';
import '../../../core/widgets/status_chip.dart';
import '../../../data/mock/mock_state.dart';
import '../../../data/models/trusttag_models.dart';

/// Guided claim drafting with explicit confirmation before submission.
class ClaimsScreen extends ConsumerStatefulWidget {
  const ClaimsScreen({super.key});

  @override
  ConsumerState<ClaimsScreen> createState() => _ClaimsScreenState();
}

class _ClaimsScreenState extends ConsumerState<ClaimsScreen> {
  final _descController = TextEditingController();
  String? _selectedWarrantyId;
  ClaimRecord? _draft;

  @override
  void dispose() {
    _descController.dispose();
    super.dispose();
  }

  void _buildDraft(WarrantyRecord warranty) {
    final desc = _descController.text.trim();
    if (desc.isEmpty) return;
    setState(() {
      _draft = ref.read(mockAppProvider.notifier).buildClaimDraft(
            warranty: warranty,
            description: desc,
          );
    });
  }

  void _submitDraft() {
    final draft = _draft;
    if (draft == null) return;
    ref.read(mockAppProvider.notifier).submitClaim(draft);
    setState(() {
      _draft = null;
      _descController.clear();
    });
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Claim ${draft.id} submitted to ${draft.brand}.')),
    );
  }

  TrustStatus _chipStatus(ClaimStatus status) {
    return switch (status) {
      ClaimStatus.approvedByManufacturer => TrustStatus.active,
      ClaimStatus.declinedByManufacturer => TrustStatus.declined,
      ClaimStatus.moreInfoNeeded => TrustStatus.expiringSoon,
      ClaimStatus.closed => TrustStatus.expired,
      _ => TrustStatus.inReview,
    };
  }

  @override
  Widget build(BuildContext context) {
    final appState = ref.watch(mockAppProvider);
    final warranties = appState.warranties;
    final selected = warranties.firstWhere(
      (w) => w.id == _selectedWarrantyId,
      orElse: () => warranties.first,
    );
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
            Text(AppStrings.claimsTitle, style: textTheme.titleLarge),
            const SizedBox(height: AppSpace.xs),
            Text(AppStrings.claimReviewNote, style: textTheme.bodyMedium),
            const SizedBox(height: AppSpace.l),
            Container(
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
                  Text(AppStrings.newClaimTitle, style: textTheme.titleMedium),
                  const SizedBox(height: AppSpace.m),
                  DropdownButtonFormField<String>(
                    initialValue: selected.id,
                    decoration: const InputDecoration(
                      labelText: AppStrings.selectWarrantyLabel,
                    ),
                    items: [
                      for (final w in warranties)
                        DropdownMenuItem(
                          value: w.id,
                          child: Text('${w.brand} ${w.model}'),
                        ),
                    ],
                    onChanged: (v) => setState(() {
                      _selectedWarrantyId = v;
                      _draft = null;
                    }),
                  ),
                  const SizedBox(height: AppSpace.m),
                  TextField(
                    controller: _descController,
                    maxLines: 3,
                    decoration: const InputDecoration(
                      labelText: AppStrings.issueDescriptionLabel,
                      hintText: 'Example: Motor stopped spinning during wash cycle',
                    ),
                  ),
                  const SizedBox(height: AppSpace.m),
                  FilledButton(
                    onPressed: () => _buildDraft(selected),
                    child: const Text(AppStrings.draftClaimAction),
                  ),
                ],
              ),
            ),
            if (_draft != null) ...[
              const SizedBox(height: AppSpace.m),
              ExplanationPanel(explanation: _draft!.explanation),
              const SizedBox(height: AppSpace.s),
              Row(
                children: [
                  FilledButton.icon(
                    onPressed: _submitDraft,
                    icon: const Icon(Icons.check, size: AppSizes.iconDense),
                    label: const Text(AppStrings.confirmSubmitClaim),
                  ),
                  const SizedBox(width: AppSpace.s),
                  OutlinedButton(
                    onPressed: () => setState(() => _draft = null),
                    child: const Text(AppStrings.cancel),
                  ),
                ],
              ),
            ],
            const SizedBox(height: AppSpace.xl),
            if (appState.claims.isEmpty)
              const EmptyState(
                icon: Icons.assignment_outlined,
                title: AppStrings.claimsEmptyTitle,
                message: AppStrings.claimsEmptyBody,
              )
            else
              for (final claim in appState.claims) ...[
                Container(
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
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              claim.productLabel,
                              style: textTheme.titleMedium,
                            ),
                          ),
                          StatusChip(status: _chipStatus(claim.status)),
                        ],
                      ),
                      const SizedBox(height: AppSpace.xs),
                      Text(
                        '${claim.id} • ${Formatters.formatTimeIst(claim.createdAt)}',
                        style: AppTypography.mono(palette.textSecondary),
                      ),
                      const SizedBox(height: AppSpace.s),
                      Text(claim.description, style: textTheme.bodyMedium),
                      const SizedBox(height: AppSpace.s),
                      Text(
                        'Advisory category: ${claim.suggestedCategory.name}',
                        style: textTheme.bodySmall,
                      ),
                      const SizedBox(height: AppSpace.m),
                      ExplanationPanel(explanation: claim.explanation),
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
