import 'package:flutter/material.dart';

import '../../../../app/widgets/adaptive_card_row.dart';
import '../../../../app/widgets/skeleton/skeleton.dart';
import '../../../../core/platform/app_layout.dart';
import '../../../home/presentation/widgets/home_sizes.dart';
import 'bundle_format.dart';

/// Skeletons for bundles. Sizes mirror `BundleCard`, the bundles page, the
/// bundle page and the «باقاتي» tiles so nothing moves when content arrives.

/// Bones of one `BundleCard` (no shimmer of its own: put it under an
/// [AppShimmer]).
class BundleCardSkeleton extends StatelessWidget {
  const BundleCardSkeleton({super.key, this.width, this.height});

  final double? width;
  final double? height;

  @override
  Widget build(BuildContext context) {
    return SkeletonCard(
      width: width,
      height: height ?? BundleSizes.cardHeight,
      radius: 16,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Expanded(
            child: SkeletonBox(
              borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                const SkeletonText(fontSize: 17, width: 170),
                const SkeletonText(
                  fontSize: 12.5,
                  lineHeight: 1.5,
                  lines: 2,
                  lastLineWidthFactor: 0.55,
                ),
                const SizedBox(height: 8),
                Row(
                  children: const [
                    SkeletonAvatar(size: 28),
                    SizedBox(width: 6),
                    SkeletonChip(width: 78),
                    SizedBox(width: 6),
                    SkeletonChip(width: 64),
                  ],
                ),
                const SizedBox(height: 19),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: const [
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        SkeletonText(
                          fontSize: 11.5,
                          width: 70,
                          lineHeight: 1.3,
                        ),
                        SkeletonText(fontSize: 18, width: 110, lineHeight: 1.3),
                      ],
                    ),
                    Spacer(),
                    SkeletonText(fontSize: 11, width: 92),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// The home page's bundles row while it loads: the title and two cards.
class HomeBundlesSkeleton extends StatelessWidget {
  const HomeBundlesSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    return AppShimmer(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              SkeletonText(fontSize: HomeSizes.sectionTitle, width: 70),
              SkeletonText(fontSize: HomeSizes.sectionMore, width: 44),
            ],
          ),
          const SizedBox(height: 12),
          SizedBox(
            height: BundleSizes.cardHeight + 12,
            child: ListView.separated(
              primary: false,
              physics: const NeverScrollableScrollPhysics(),
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.only(bottom: 12),
              itemCount: 3,
              separatorBuilder: (_, _) =>
                  SizedBox(width: HomeSizes.sectionCardSpacing),
              itemBuilder: (_, _) =>
                  BundleCardSkeleton(width: BundleSizes.homeCardWidth),
            ),
          ),
          SizedBox(height: HomeSizes.sectionGap - 12),
        ],
      ),
    );
  }
}

/// A grid of bundle cards on the bundles page (first load), the same
/// columns as the real grid.
class BundleGridSkeleton extends StatelessWidget {
  const BundleGridSkeleton({super.key, this.count = 4});

  final int count;

  @override
  Widget build(BuildContext context) {
    return AppShimmer(
      child: ResponsiveCardWrap(
        scrollable: false,
        minItemWidth: BundleSizes.gridMinWidth,
        spacing: 16,
        itemCount: AppLayout.isWide(context) ? count + 2 : count,
        itemBuilder: (_, _) => const BundleCardSkeleton(),
      ),
    );
  }
}

/// The filter pills while the first page loads.
class BundlePillsSkeleton extends StatelessWidget {
  const BundlePillsSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    return AppShimmer(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            spacing: 10,
            children: [
              for (final width in const [96.0, 104.0, 104.0])
                SkeletonBox(
                  width: width,
                  height: 40,
                  borderRadius: BorderRadius.circular(14),
                ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            spacing: 8,
            children: [
              for (final width in const [84.0, 90.0, 90.0])
                SkeletonBox(
                  width: width,
                  height: 34,
                  borderRadius: BorderRadius.circular(12),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

/// One included course row on the bundle page.
class BundleCourseRowSkeleton extends StatelessWidget {
  const BundleCourseRowSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    return SkeletonCard(
      height: 108,
      radius: 14,
      padding: const EdgeInsets.all(10),
      child: Row(
        children: [
          SkeletonBox(
            width: 88,
            height: 88,
            borderRadius: BorderRadius.circular(12),
          ),
          const SizedBox(width: 12),
          const Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                SkeletonText(fontSize: 15, width: 160),
                SizedBox(height: 4),
                SkeletonText(fontSize: 12, width: 110),
                SizedBox(height: 8),
                Row(
                  children: [
                    SkeletonChip(width: 70),
                    SizedBox(width: 6),
                    SkeletonChip(width: 60),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// The bundle page's first load: hero, title, description, price box and
/// course rows.
class BundleDetailsSkeleton extends StatelessWidget {
  const BundleDetailsSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    final wide = AppLayout.isWide(context);
    final main = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SkeletonBox(
          height: wide ? 320 : 200,
          width: double.infinity,
          borderRadius: BorderRadius.circular(20),
        ),
        const SizedBox(height: 16),
        const SkeletonText(fontSize: 22, width: 220),
        const SizedBox(height: 4),
        const SkeletonText(fontSize: 13, width: 150),
        const SizedBox(height: 12),
        const SkeletonText(fontSize: 14, lineHeight: 1.7, lines: 3),
        const SizedBox(height: 20),
        if (!wide) ...[
          SkeletonBox(
            height: 150,
            width: double.infinity,
            borderRadius: BorderRadius.circular(18),
          ),
          const SizedBox(height: 20),
        ],
        const SkeletonText(fontSize: 17, width: 160),
        const SizedBox(height: 12),
        for (var i = 0; i < 3; i++) ...[
          const BundleCourseRowSkeleton(),
          const SizedBox(height: 12),
        ],
      ],
    );
    return AppShimmer(
      child: SingleChildScrollView(
        physics: const NeverScrollableScrollPhysics(),
        padding: const EdgeInsets.all(16),
        child: wide
            ? Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(child: main),
                  const SizedBox(width: 24),
                  SizedBox(
                    width: 380,
                    child: SkeletonBox(
                      height: 320,
                      borderRadius: BorderRadius.circular(18),
                    ),
                  ),
                ],
              )
            : main,
      ),
    );
  }
}

/// One «باقاتي» tile (subscriptions page).
class MyBundleTileSkeleton extends StatelessWidget {
  const MyBundleTileSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    return AppShimmer(
      child: SkeletonCard(
        height: 92,
        radius: 14,
        padding: const EdgeInsets.all(10),
        child: Row(
          children: [
            SkeletonBox(
              width: 72,
              height: 72,
              borderRadius: BorderRadius.circular(12),
            ),
            const SizedBox(width: 12),
            const Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  SkeletonText(fontSize: 15, width: 150),
                  SizedBox(height: 6),
                  SkeletonText(fontSize: 11, width: 120),
                ],
              ),
            ),
            const SkeletonAvatar(size: 30),
          ],
        ),
      ),
    );
  }
}
