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

/// Guided claim drafting with advisory checks and collapsible explanations.
class ClaimsScreen extends ConsumerStatefulWidget {
  const ClaimsScreen({super.key});

  @override
  ConsumerState<ClaimsScreen> createState() => _ClaimsScreenState();
}

class _ClaimsScreenState extends ConsumerState<ClaimsScreen> {
  final _descController = TextEditingController();
  String? _selectedWarrantyId;
  ClaimRecord? _draft;
  String? _serverDraftId;
  String? _confirmationToken;

  @override
  void dispose() {
    _descController.dispose();
    super.dispose();
  }

  Future<void> _buildDraft(WarrantyRecord warranty) async {
    final desc = _descController.text.trim();
    if (desc.isEmpty) return;
    final messenger = ScaffoldMessenger.of(context);
    try {
      final result = await ref.read(mockAppProvider.notifier).startClaimDraftLive(
            warranty: warranty,
            description: desc,
          );
      if (!mounted) return;
      setState(() {
        _draft = result.draft;
        _serverDraftId = result.draftId;
        _confirmationToken = result.confirmationToken;
      });
    } on Object catch (err) {
      if (!mounted) return;
      messenger.showSnackBar(
        SnackBar(content: Text('Could not draft claim: $err')),
      );
    }
  }

  Future<void> _submitDraft() async {
    final draft = _draft;
    if (draft == null) return;
    final messenger = ScaffoldMessenger.of(context);
    try {
      final claimId = await ref.read(mockAppProvider.notifier).submitClaimLive(
            draft: draft,
            draftId: _serverDraftId,
            confirmationToken: _confirmationToken,
          );
      if (!mounted) return;
      setState(() {
        _draft = null;
        _serverDraftId = null;
        _confirmationToken = null;
        _descController.clear();
      });
      messenger.showSnackBar(
        SnackBar(content: Text('Claim $claimId submitted to ${draft.brand}.')),
      );
    } on Object catch (err) {
      if (!mounted) return;
      messenger.showSnackBar(
        SnackBar(content: Text('Could not submit claim: $err')),
      );
    }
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
    if (warranties.isEmpty) {
      return const Padding(
        padding: EdgeInsets.all(AppSpace.l),
        child: EmptyState(
          icon: Icons.assignment_outlined,
          title: AppStrings.claimsEmptyTitle,
          message: AppStrings.claimsEmptyBody,
        ),
      );
    }
    final selected =
        appState.warrantiesById[_selectedWarrantyId] ?? warranties.first;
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
          padding: EdgeInsets.fromLTRB(
            padding,
            padding,
            padding,
            padding + AppSpace.xxxxl + AppSpace.xl,
          ),
          children: [
            Text(AppStrings.claimsTitle, style: textTheme.titleLarge),
            const SizedBox(height: AppSpace.xs),
            Text(AppStrings.claimReviewNote, style: textTheme.bodyMedium),
            const SizedBox(height: AppSpace.l),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(AppSpace.l),
              decoration: AppDecorations.card(palette),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        width: AppSpace.xxl,
                        height: AppSpace.xxl,
                        decoration: BoxDecoration(
                          color: palette.primarySoft,
                          borderRadius: BorderRadius.circular(AppRadius.input),
                        ),
                        child: Icon(
                          Icons.edit_note_rounded,
                          size: AppSizes.iconDefault,
                          color: palette.primary,
                        ),
                      ),
                      const SizedBox(width: AppSpace.s),
                      Expanded(
                        child: Text(
                          AppStrings.newClaimTitle,
                          style: textTheme.titleMedium,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpace.m),
                  DropdownButtonFormField<String>(
                    initialValue: selected.id,
                    isExpanded: true,
                    decoration: const InputDecoration(
                      labelText: AppStrings.selectWarrantyLabel,
                    ),
                    items: [
                      for (final w in warranties)
                        DropdownMenuItem(
                          value: w.id,
                          child: Text(
                            '${w.brand} ${w.model}',
                            overflow: TextOverflow.ellipsis,
                          ),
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
                  SizedBox(
                    width: double.infinity,
                    height: AppSizes.buttonMobileHeight,
                    child: FilledButton(
                      onPressed: () => _buildDraft(selected),
                      child: const Text(AppStrings.draftClaimAction),
                    ),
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
                  Expanded(
                    child: SizedBox(
                      height: AppSizes.buttonMobileHeight,
                      child: FilledButton.icon(
                        onPressed: _submitDraft,
                        icon: const Icon(Icons.check, size: AppSizes.iconDense),
                        label: const Text(AppStrings.confirmSubmitClaim),
                      ),
                    ),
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
                  decoration: AppDecorations.card(palette),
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
                      _ClaimProgressBar(status: claim.status, palette: palette),
                      const SizedBox(height: AppSpace.m),
                      ExplanationPanel(
                        explanation: claim.explanation,
                        initiallyExpanded: false,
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

class _ClaimProgressBar extends StatelessWidget {
  const _ClaimProgressBar({required this.status, required this.palette});

  final ClaimStatus status;
  final AppPalette palette;

  @override
  Widget build(BuildContext context) {
    final step = switch (status) {
      ClaimStatus.submitted => 1,
      ClaimStatus.inReview || ClaimStatus.moreInfoNeeded => 2,
      ClaimStatus.approvedByManufacturer ||
      ClaimStatus.declinedByManufacturer ||
      ClaimStatus.closed =>
        3,
    };
    final labels = ['Submitted', 'In review', 'Decision'];
    return Row(
      children: [
        for (var i = 0; i < 3; i++)
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  height: AppSpace.xs,
                  margin: EdgeInsets.only(right: i < 2 ? AppSpace.xs : 0),
                  decoration: BoxDecoration(
                    color: i < step ? palette.primary : palette.neutralSoft,
                    borderRadius: BorderRadius.circular(AppRadius.pill),
                  ),
                ),
                const SizedBox(height: AppSpace.xs),
                Text(
                  labels[i],
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ],
            ),
          ),
      ],
    );
  }
}
