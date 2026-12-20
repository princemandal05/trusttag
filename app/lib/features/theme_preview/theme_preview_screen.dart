import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/router/app_router.dart';
import '../../core/router/role_stub_screen.dart';
import '../../core/strings.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/tokens.dart';
import '../../core/widgets/empty_state.dart';
import '../../core/widgets/inline_error.dart';
import '../../core/widgets/skeleton_block.dart';
import '../../core/widgets/status_chip.dart';

/// Phase 0 showcase verifying tokens, light/dark themes, typography, and widgets.
class ThemePreviewScreen extends ConsumerWidget {
  const ThemePreviewScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isDesktop =
        MediaQuery.sizeOf(context).width >= AppSizes.compactBreakpoint;
    final padding = isDesktop ? AppSpace.xxl : AppSpace.l;

    return Scaffold(
      appBar: AppBar(
        title: const Text(AppStrings.themePreviewTitle),
        actions: [
          IconButton(
            tooltip: AppStrings.toggleThemeLabel,
            onPressed: () => ref.read(themeModeProvider.notifier).toggle(),
            icon: Icon(
              Theme.of(context).brightness == Brightness.dark
                  ? Icons.light_mode_outlined
                  : Icons.dark_mode_outlined,
              size: AppSizes.iconDefault,
            ),
          ),
          const SizedBox(width: AppSpace.s),
        ],
      ),
      body: Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: AppSizes.contentMaxWidth),
          child: SingleChildScrollView(
            padding: EdgeInsets.all(padding),
            child: const Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _TypographySection(),
                SizedBox(height: AppSpace.xl),
                _ColorSwatchesSection(),
                SizedBox(height: AppSpace.xl),
                _StatusChipsSection(),
                SizedBox(height: AppSpace.xl),
                _SharedStatesSection(),
                SizedBox(height: AppSpace.xl),
                _RoleRouterSection(),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _TypographySection extends StatelessWidget {
  const _TypographySection();

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final textTheme = Theme.of(context).textTheme;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AppSpace.l),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              AppStrings.previewTypographyHeading,
              style: textTheme.titleMedium,
            ),
            const SizedBox(height: AppSpace.m),
            Text(AppStrings.appName, style: textTheme.headlineLarge),
            const SizedBox(height: AppSpace.xs),
            Text(
              AppStrings.previewSampleProduct,
              style: textTheme.titleLarge,
            ),
            const SizedBox(height: AppSpace.xs),
            Text(
              AppStrings.previewSampleSerial,
              style: AppTypography.mono(palette.textPrimary),
            ),
            const SizedBox(height: AppSpace.xs),
            Text(AppStrings.previewSampleDates, style: textTheme.bodyMedium),
            const SizedBox(height: AppSpace.xs),
            Text(AppStrings.previewSampleCaption, style: textTheme.bodySmall),
          ],
        ),
      ),
    );
  }
}

class _ColorSwatchesSection extends StatelessWidget {
  const _ColorSwatchesSection();

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final swatches = <({String name, Color color})>[
      (name: 'primary', color: palette.primary),
      (name: 'primarySoft', color: palette.primarySoft),
      (name: 'background', color: palette.background),
      (name: 'surface', color: palette.surface),
      (name: 'success', color: palette.success),
      (name: 'warning', color: palette.warning),
      (name: 'danger', color: palette.danger),
      (name: 'info', color: palette.info),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          AppStrings.previewColorsHeading,
          style: Theme.of(context).textTheme.titleMedium,
        ),
        const SizedBox(height: AppSpace.s),
        Wrap(
          spacing: AppSpace.s,
          runSpacing: AppSpace.s,
          children: [
            for (final item in swatches)
              _ColorSwatchTile(label: item.name, color: item.color),
          ],
        ),
      ],
    );
  }
}

class _ColorSwatchTile extends StatelessWidget {
  const _ColorSwatchTile({required this.label, required this.color});

  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Container(
      padding: const EdgeInsets.all(AppSpace.s),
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
          Container(
            width: AppSizes.skeletonChipWidth,
            height: AppSizes.swatchHeight,
            decoration: BoxDecoration(
              color: color,
              borderRadius: BorderRadius.circular(AppRadius.input),
              border: Border.all(
                color: palette.border,
                width: AppSizes.borderWidth,
              ),
            ),
          ),
          const SizedBox(height: AppSpace.xs),
          Text(label, style: Theme.of(context).textTheme.bodySmall),
        ],
      ),
    );
  }
}

class _StatusChipsSection extends StatelessWidget {
  const _StatusChipsSection();

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          AppStrings.previewStatusHeading,
          style: Theme.of(context).textTheme.titleMedium,
        ),
        const SizedBox(height: AppSpace.s),
        const Wrap(
          spacing: AppSpace.s,
          runSpacing: AppSpace.s,
          children: [
            StatusChip(status: TrustStatus.active),
            StatusChip(status: TrustStatus.expiringSoon, daysRemaining: 7),
            StatusChip(status: TrustStatus.expired),
            StatusChip(status: TrustStatus.inReview),
            StatusChip(status: TrustStatus.declined),
          ],
        ),
      ],
    );
  }
}

class _SharedStatesSection extends StatelessWidget {
  const _SharedStatesSection();

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          AppStrings.previewStatesHeading,
          style: Theme.of(context).textTheme.titleMedium,
        ),
        const SizedBox(height: AppSpace.s),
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
          child: const Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  SkeletonBlock(
                    width: AppSizes.skeletonTitleWidth,
                    height: AppSizes.skeletonTitleHeight,
                  ),
                  SkeletonBlock(
                    width: AppSizes.skeletonChipWidth,
                    height: AppSizes.skeletonChipHeight,
                    borderRadius: AppRadius.pill,
                  ),
                ],
              ),
              SizedBox(height: AppSpace.s),
              SkeletonBlock(height: AppSizes.skeletonLineHeight),
            ],
          ),
        ),
        const SizedBox(height: AppSpace.m),
        EmptyState(
          icon: Icons.inventory_2_outlined,
          title: AppStrings.previewEmptyTitle,
          message: AppStrings.previewEmptyBody,
          actionLabel: AppStrings.previewEmptyAction,
          onAction: () {},
        ),
        const SizedBox(height: AppSpace.m),
        InlineError(
          message: AppStrings.errorForCode('RETAILER_NOT_AUTHORISED'),
          onRetry: () {},
        ),
      ],
    );
  }
}

class _RoleRouterSection extends StatelessWidget {
  const _RoleRouterSection();

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          AppStrings.switchRoleHeading,
          style: Theme.of(context).textTheme.titleMedium,
        ),
        const SizedBox(height: AppSpace.s),
        const RoleSwitcherBar(),
      ],
    );
  }
}
