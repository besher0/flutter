import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/common/constant/configuration/paid_content_policy.dart';
import '../../../../core/enums/request_status.dart';
import '../../../../core/platform/app_layout.dart';
import '../../../home/presentation/widgets/desktop_shell.dart';
import '../../../home/presentation/widgets/home_sizes.dart';
import '../../../home/presentation/widgets/section_header.dart';
import '../bloc/bundles_bloc.dart';
import '../screens/bundles_screen.dart';
import 'bundle_card.dart';
import 'bundle_format.dart';
import 'bundle_skeletons.dart';

/// Shows the «الباقات» tab (phone bottom bar or desktop sidebar).
void openBundlesTab() {
  StudentShellNavigation.requested.value = StudentSection.bundles;
}

/// The student home's «الباقات» row: the college's first bundles, like the
/// other home rows, with «المزيد» opening the bundles tab. Hidden when there
/// are none (or the request failed) and with the paid content.
class HomeBundlesSection extends StatelessWidget {
  const HomeBundlesSection({super.key});

  @override
  Widget build(BuildContext context) {
    if (PaidContentPolicy.hidePaid) return const SizedBox.shrink();
    return BlocBuilder<BundlesBloc, BundlesState>(
      buildWhen: (p, c) =>
          p.homeStatus != c.homeStatus || p.homeBundles != c.homeBundles,
      builder: (context, state) {
        final bundles = state.homeBundles;
        if (bundles.isEmpty) {
          // Skeleton for the first load only; then hidden when empty.
          return state.homeStatus == Status.init || state.homeStatus.isLoading
              ? const HomeBundlesSkeleton()
              : const SizedBox.shrink();
        }
        final width = BundleSizes.homeCardWidth;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            SectionHeader(title: 'الباقات', onMoreTap: openBundlesTab),
            const SizedBox(height: 12),
            SizedBox(
              // Room under the cards for their shadow.
              height: BundleSizes.homeCardHeight + 12,
              // Desktop: the mouse drags the row too.
              child: HorizontalMouseDrag(
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.only(bottom: 12),
                  itemCount: bundles.length,
                  separatorBuilder: (_, _) =>
                      SizedBox(width: HomeSizes.sectionCardSpacing),
                  itemBuilder: (context, i) => BundleCard(
                    bundle: bundles[i],
                    width: width,
                    height: BundleSizes.homeCardHeight,
                    onTap: () => openBundleDetails(context, bundles[i].id),
                  ),
                ),
              ),
            ),
            SizedBox(height: HomeSizes.sectionGap - 12),
          ],
        );
      },
    );
  }
}
