import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../../app/widgets/adaptive_card_row.dart';
import '../../../../app/widgets/empty_content_state.dart';
import '../../../../app/widgets/loading_indicator/inline_loader.dart';
import '../../../../app/widgets/title_app_bar.dart';
import '../../../../app/widgets/try_again_widget.dart';
import '../../../../core/platform/app_layout.dart';
import '../../../../core/routes/router.dart';
import '../../../../core/theme/app_colors.dart';
import '../bloc/bundles_bloc.dart';
import '../widgets/bundle_card.dart';
import '../widgets/bundle_filter_pills.dart';
import '../widgets/bundle_format.dart';
import '../widgets/bundle_skeletons.dart';

/// Opens a bundle's page.
void openBundleDetails(BuildContext context, String bundleId) {
  context.push('${GRouter.config.applicationRoutes.bundleDetails}/$bundleId');
}

/// The «الباقات» tab: the college's bundles, filtered by year and semester
/// (a bundle shows when one of its courses matches), one card per row on a
/// phone and a grid on wider screens, with infinite scroll and
/// pull-to-refresh.
class BundlesScreen extends StatefulWidget {
  const BundlesScreen({super.key});

  @override
  State<BundlesScreen> createState() => _BundlesScreenState();
}

class _BundlesScreenState extends State<BundlesScreen> {
  @override
  void initState() {
    super.initState();
    // Coming back to the tab keeps the list and its filters on screen and
    // refreshes it quietly: on Windows there is no pull-to-refresh, and a
    // list loaded once (even an empty one) stayed until the app restarted.
    context.read<BundlesBloc>().add(LoadBundles());
  }

  /// Completes when the first page arrived (the spinner waits for it).
  Future<void> _refresh() async {
    final bloc = context.read<BundlesBloc>();
    var sawLoading = false;
    final done = bloc.stream
        .firstWhere((state) {
          if (state.bundles.isLoading) {
            sawLoading = true;
            return false;
          }
          return sawLoading;
        })
        .timeout(const Duration(seconds: 30), onTimeout: () => bloc.state);
    bloc.add(LoadBundles());
    await done;
  }

  bool _onScroll(ScrollNotification notification) {
    final metrics = notification.metrics;
    // After a failed page the footer's button retries (not every scroll).
    if (context.read<BundlesBloc>().state.bundles.isFailure) return false;
    if (metrics.axis == Axis.vertical &&
        metrics.maxScrollExtent > 0 &&
        metrics.pixels >= 0.7 * metrics.maxScrollExtent) {
      context.read<BundlesBloc>().add(LoadMoreBundles());
    }
    return false;
  }

  @override
  Widget build(BuildContext context) {
    final padding = AppLayout.pick(phone: 16.0, tablet: 20.0, desktop: 24.0);
    return Scaffold(
      appBar: const TitleAppBar(title: 'الباقات'),
      body: SafeArea(
        child: BlocBuilder<BundlesBloc, BundlesState>(
          buildWhen: (p, c) =>
              p.bundles != c.bundles ||
              p.filters != c.filters ||
              p.yearId != c.yearId ||
              p.seasonId != c.seasonId,
          builder: (context, state) {
            final list = state.bundles;
            final firstLoad =
                list.items.isEmpty && (list.isInitial || list.isLoading);
            final filtered = state.yearId != null || state.seasonId != null;
            return RefreshIndicator(
              onRefresh: _refresh,
              child: NotificationListener<ScrollNotification>(
                onNotification: _onScroll,
                child: CustomScrollView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  slivers: [
                    SliverToBoxAdapter(
                      child: Padding(
                        padding: EdgeInsets.fromLTRB(padding, 12, padding, 16),
                        child: const _BundlesIntro(),
                      ),
                    ),
                    SliverToBoxAdapter(
                      child: AnimatedSwitcher(
                        duration: const Duration(milliseconds: 250),
                        child: firstLoad && state.filters.isEmpty
                            ? Padding(
                                key: const ValueKey('pills-skeleton'),
                                padding: EdgeInsets.symmetric(
                                  horizontal: padding,
                                ),
                                child: const BundlePillsSkeleton(),
                              )
                            : state.filters.isEmpty
                            ? const SizedBox.shrink()
                            : BundleFilterPills(
                                key: const ValueKey('pills'),
                                filters: state.filters,
                                yearId: state.yearId,
                                seasonId: state.seasonId,
                                padding: EdgeInsets.symmetric(
                                  horizontal: padding,
                                ),
                                onYear: (id) => context.read<BundlesBloc>().add(
                                  SelectBundleYear(id),
                                ),
                                onSeason: (id) => context
                                    .read<BundlesBloc>()
                                    .add(SelectBundleSeason(id)),
                              ),
                      ),
                    ),
                    const SliverToBoxAdapter(child: SizedBox(height: 18)),
                    if (firstLoad)
                      SliverPadding(
                        padding: EdgeInsets.symmetric(horizontal: padding),
                        sliver: const SliverToBoxAdapter(
                          child: BundleGridSkeleton(),
                        ),
                      )
                    else if (list.items.isEmpty && list.isFailure)
                      SliverFillRemaining(
                        hasScrollBody: false,
                        child: Center(
                          child: TryAgainWidget(
                            onPress: () =>
                                context.read<BundlesBloc>().add(LoadBundles()),
                          ),
                        ),
                      )
                    else if (list.items.isEmpty)
                      // `hasScrollBody: true`: the empty state scrolls itself
                      // (LayoutBuilder), and `false` asks it for intrinsic
                      // sizes, which a LayoutBuilder can't give (blank page).
                      SliverFillRemaining(
                        child: EmptyContentState(
                          kind: EmptyContentKind.bundles,
                          title: filtered
                              ? 'لا توجد باقات لهذا الاختيار'
                              : 'لا توجد باقات حالياً',
                          message: filtered
                              ? 'جرّب سنة أو فصلاً آخر'
                              : 'ستظهر هنا باقات كليتك فور توفرها',
                        ),
                      )
                    else ...[
                      SliverPadding(
                        padding: EdgeInsets.symmetric(horizontal: padding),
                        sliver: SliverToBoxAdapter(
                          child: ResponsiveCardWrap(
                            scrollable: false,
                            spacing: 16,
                            minItemWidth: BundleSizes.gridMinWidth,
                            itemCount: list.items.length,
                            itemBuilder: (context, i) {
                              final bundle = list.items[i];
                              return BundleCard(
                                bundle: bundle,
                                onTap: () =>
                                    openBundleDetails(context, bundle.id),
                              );
                            },
                          ),
                        ),
                      ),
                      SliverToBoxAdapter(
                        child: _ListFooter(
                          loading: list.isLoading,
                          failed: list.isFailure,
                          onRetry: () => context.read<BundlesBloc>().add(
                            LoadMoreBundles(),
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

/// A short line on what bundles are, on Coursaty's teal.
class _BundlesIntro extends StatelessWidget {
  const _BundlesIntro();

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(18),
        gradient: LinearGradient(
          begin: AlignmentDirectional.topStart,
          end: AlignmentDirectional.bottomEnd,
          colors: dark
              ? const [Color(0xFF1F6366), Color(0xFF15474A)]
              : const [Color(0xFF2A8C90), Color(0xFF1F6366)],
        ),
        boxShadow: [
          BoxShadow(
            color: AppColors.primary.withValues(alpha: dark ? 0.2 : 0.25),
            blurRadius: 14,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: Row(
        children: [
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.16),
              borderRadius: BorderRadius.circular(14),
            ),
            child: const Icon(
              Icons.inventory_2_rounded,
              color: Colors.white,
              size: 26,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'وفّر أكثر مع الباقات',
                  style: GoogleFonts.cairo(
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                    color: Colors.white,
                    height: 1.4,
                  ),
                ),
                Text(
                  'كورسات مختارة من كليتك معاً بسعر مخفّض',
                  style: GoogleFonts.cairo(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w500,
                    color: Colors.white.withValues(alpha: 0.85),
                    height: 1.5,
                  ),
                ),
              ],
            ),
          ),
          const Icon(
            Icons.auto_awesome_rounded,
            color: AppColors.secondary,
            size: 22,
          ),
        ],
      ),
    );
  }
}

class _ListFooter extends StatelessWidget {
  const _ListFooter({
    required this.loading,
    required this.failed,
    required this.onRetry,
  });

  final bool loading;
  final bool failed;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    if (loading) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 22),
        child: Center(child: InlineLoader(size: 24)),
      );
    }
    if (failed) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 12),
        child: Center(
          child: TextButton.icon(
            onPressed: onRetry,
            icon: const Icon(Icons.refresh_rounded),
            label: Text(
              'تعذر تحميل المزيد، إعادة المحاولة',
              style: GoogleFonts.cairo(fontWeight: FontWeight.w700),
            ),
          ),
        ),
      );
    }
    return const SizedBox(height: 24);
  }
}
