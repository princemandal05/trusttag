import 'package:flutter/material.dart';

import '../theme/tokens.dart';
import 'skeleton_block.dart';

/// Skeleton placeholder matching the exact proportions of [WarrantyCard].
class WarrantyCardSkeleton extends StatelessWidget {
  const WarrantyCardSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Container(
      padding: const EdgeInsets.all(AppSpace.m),
      decoration: AppDecorations.card(palette),
      child: const Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SkeletonBlock(
            height: AppSizes.cardThumbHeight,
            borderRadius: AppRadius.input,
          ),
          SizedBox(height: AppSpace.s),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SkeletonBlock(
                width: AppSizes.avatarSize,
                height: AppSizes.avatarSize,
                borderRadius: AppRadius.pill,
              ),
              SizedBox(width: AppSpace.s),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SkeletonBlock(
                      width: AppSizes.skeletonTitleWidth,
                      height: AppSizes.skeletonLineHeight,
                    ),
                    SizedBox(height: AppSpace.xs),
                    SkeletonBlock(height: AppSizes.skeletonLineHeight),
                    SizedBox(height: AppSpace.s),
                    SkeletonBlock(
                      width: AppSizes.skeletonChipWidth,
                      height: AppSizes.skeletonChipHeight,
                      borderRadius: AppRadius.pill,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Responsive sliver skeleton matching [WalletHomeScreen]'s 1/2/3-column grid.
class WarrantyGridSkeleton extends StatelessWidget {
  const WarrantyGridSkeleton({
    super.key,
    this.itemCount = 6,
  });

  final int itemCount;

  @override
  Widget build(BuildContext context) {
    return SliverLayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.crossAxisExtent;
        final int columns = width >= AppSizes.threeColBreakpoint
            ? 3
            : (width >= AppSizes.twoColBreakpoint ? 2 : 1);

        if (columns == 1) {
          return SliverList.separated(
            itemCount: itemCount,
            separatorBuilder: (_, _) => const SizedBox(height: AppSpace.l),
            itemBuilder: (_, _) => const WarrantyCardSkeleton(),
          );
        }

        return SliverGrid.builder(
          itemCount: itemCount,
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: columns,
            crossAxisSpacing: AppSpace.l,
            mainAxisSpacing: AppSpace.l,
            mainAxisExtent: AppSizes.cardGridExtent,
          ),
          itemBuilder: (_, _) => const WarrantyCardSkeleton(),
        );
      },
    );
  }
}

/// Skeleton placeholder matching claim cards in [ClaimsScreen].
class ClaimCardSkeleton extends StatelessWidget {
  const ClaimCardSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(AppSpace.l),
      decoration: AppDecorations.card(palette),
      child: const Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: SkeletonBlock(height: AppSizes.skeletonTitleHeight),
              ),
              SizedBox(width: AppSpace.m),
              SkeletonBlock(
                width: AppSizes.skeletonChipWidth,
                height: AppSizes.skeletonChipHeight,
                borderRadius: AppRadius.pill,
              ),
            ],
          ),
          SizedBox(height: AppSpace.s),
          SkeletonBlock(
            width: AppSizes.skeletonTitleWidth,
            height: AppSizes.skeletonLineHeight,
          ),
          SizedBox(height: AppSpace.s),
          SkeletonBlock(height: AppSizes.skeletonLineHeight),
          SizedBox(height: AppSpace.xs),
          SkeletonBlock(height: AppSizes.skeletonLineHeight),
        ],
      ),
    );
  }
}

/// Skeleton placeholder matching [WarrantyDetailScreen] header and facts card.
class DetailScreenSkeleton extends StatelessWidget {
  const DetailScreenSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SkeletonBlock(
          height: AppSizes.heroOrbLarge,
          borderRadius: AppRadius.hero,
        ),
        const SizedBox(height: AppSpace.m),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(AppSpace.l),
          decoration: AppDecorations.card(palette),
          child: const Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SkeletonBlock(
                width: AppSizes.skeletonTitleWidth,
                height: AppSizes.skeletonTitleHeight,
              ),
              SizedBox(height: AppSpace.m),
              SkeletonBlock(height: AppSizes.skeletonLineHeight),
              SizedBox(height: AppSpace.s),
              SkeletonBlock(height: AppSizes.skeletonLineHeight),
              SizedBox(height: AppSpace.s),
              SkeletonBlock(height: AppSizes.skeletonLineHeight),
            ],
          ),
        ),
      ],
    );
  }
}

/// Skeleton placeholder matching notification and audit log list rows.
class ListTileSkeleton extends StatelessWidget {
  const ListTileSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(AppSpace.m),
      decoration: AppDecorations.card(palette),
      child: const Row(
        children: [
          SkeletonBlock(
            width: AppSizes.avatarSize,
            height: AppSizes.avatarSize,
            borderRadius: AppRadius.pill,
          ),
          SizedBox(width: AppSpace.s),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SkeletonBlock(
                  width: AppSizes.skeletonTitleWidth,
                  height: AppSizes.skeletonLineHeight,
                ),
                SizedBox(height: AppSpace.xs),
                SkeletonBlock(height: AppSizes.skeletonLineHeight),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
