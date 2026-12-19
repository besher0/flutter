import 'dart:math';

import 'package:coursaty_student_and_teacher/features/home/presentation/pages/search_page.dart';
import 'package:coursaty_student_and_teacher/features/sales_points/presentation/bloc/sales_points_bloc.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:go_router/go_router.dart';
import '../../../../app/widgets/app_drawer.dart';
import '../../../../core/platform/app_layout.dart';
import '../../../../app/widgets/try_again_widget.dart';
import '../../../../core/common/helper/show_message.dart';
import '../../../../core/routes/router.dart';
import '../../../../core/common/constant/configuration/feature_flags.dart';
import '../../../../core/common/constant/configuration/paid_content_policy.dart';
import '../../../bundles/presentation/bloc/bundles_bloc.dart';
import '../../../bundles/presentation/widgets/home_bundles_section.dart';
import '../../../sales_points/presentation/widgets/point_of_sale_card.dart';
import '../bloc/home_bloc.dart';
import '../widgets/banner_carousel.dart';
import '../widgets/home_skeletons.dart';
import '../widgets/home_sizes.dart';

import '../widgets/section_card.dart';
import '../widgets/section_header.dart';
import '../widgets/teacher_avatar_name.dart';
import '../widgets/home_app_bar.dart';

class HomeContent extends StatelessWidget {
  const HomeContent({super.key, required this.openSearch});

  final ValueNotifier<bool> openSearch;

  @override
  Widget build(BuildContext context) {
    // Desktop shell: the sidebar holds the drawer's items and the
    // notifications, the section header the greeting and the search.
    final embedded = EmbeddedInDesktopShell.of(context);
    return Scaffold(
      appBar: embedded
          ? null
          : HomeAppBar(
              onBellTap: () {
                context.push(GRouter.config.applicationRoutes.notifications);
              },
              onSearch: () {
                openSearch.value = true;
              },
              onMenuTap: () => Scaffold.of(context).openDrawer(),
            ),
      drawer: embedded ? null : const AppDrawer(),
      body: SafeArea(
        child: ValueListenableBuilder(
          valueListenable: openSearch,
          child: BlocBuilder<HomeBloc, HomeState>(
            buildWhen: (p, c) => p.getHomeContent != c.getHomeContent,
            builder: (context, state) {
              // Skeleton only for the first load; a refresh keeps the
              // current content on screen.
              if (state.homeResponseModel == null) {
                if (state.getHomeContent.isFailed) {
                  return Center(
                    child: TryAgainWidget(
                      onPress: () => BlocProvider.of<HomeBloc>(
                        context,
                      ).add(GetHomeContentEvent()),
                    ),
                  );
                }
                if (!state.getHomeContent.isSuccess) {
                  return const HomeContentSkeleton();
                }
              }
              final banners = state.homeResponseModel?.advertisements ?? [];
              final teachers = state.homeResponseModel?.teachers ?? [];
              final programs = state.homeResponseModel?.programs ?? [];
              final subjects = state.homeResponseModel?.subjects ?? [];
              return RefreshIndicator(
                // Waits for the new content (the spinner used to vanish at
                // once, as if nothing happened).
                onRefresh: () => refreshStudentHome(context),
                child: SingleChildScrollView(
                  physics: AlwaysScrollableScrollPhysics(),
                  padding: EdgeInsets.symmetric(
                    horizontal: HomeSizes.pagePadding,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (banners.isNotEmpty) ...{
                        10.verticalSpace,
                        BannerCarousel(height: 158, banners: banners),
                        const SizedBox(height: 12),
                      },
                      if (teachers.isNotEmpty) ...{
                        SectionHeader(
                          title: 'الأساتذة',
                          onMoreTap: () => _goToTeachers(context),
                        ),
                        const SizedBox(height: 12),
                        SizedBox(
                          height: HomeSizes.teacherRowHeight,
                          // Desktop: the mouse drags the row too.
                          child: HorizontalMouseDrag(
                            child: ListView.separated(
                              scrollDirection: Axis.horizontal,
                              itemCount: teachers.length,
                              separatorBuilder: (_, _) =>
                                  SizedBox(width: HomeSizes.teacherSpacing),
                              itemBuilder: (context, i) {
                                final teacher = teachers[i];
                                return TeacherAvatarName(
                                  name: teacher.name ?? '',
                                  imageUrl: teacher.image ?? '',
                                  onTap: () {
                                    context.push(
                                      '${GRouter.config.applicationRoutes.teacherDetails}/${teacher.id}/${teacher.name}',
                                    );
                                  },
                                );
                              },
                            ),
                          ),
                        ),
                      },
                      // The college's bundles (hidden when none).
                      const HomeBundlesSection(),
                      if (subjects.isNotEmpty) ...{
                        SectionHeader(
                          title: 'المواد',
                          onMoreTap: () {
                            context.push(
                              GRouter.config.applicationRoutes.materials,
                            );
                          },
                        ),
                        const SizedBox(height: 12),
                        SizedBox(
                          height: HomeSizes.sectionCardHeight,
                          // Desktop: the mouse drags the row too.
                          child: HorizontalMouseDrag(
                            child: ListView.separated(
                              scrollDirection: Axis.horizontal,
                              itemCount: subjects.length,
                              separatorBuilder: (_, _) =>
                                  SizedBox(width: HomeSizes.sectionCardSpacing),
                              itemBuilder: (context, i) => SectionCard(
                                subject: subjects[i],
                                onTap: () {
                                  context.push(
                                    '${GRouter.config.applicationRoutes.coursesBySubject}/${subjects[i].id}/true',
                                  );
                                },
                              ),
                            ),
                          ),
                        ),
                        SizedBox(height: HomeSizes.sectionGap),
                      },
                      if (programs.isNotEmpty) ...{
                        SectionHeader(
                          title: 'البرامج',
                          onMoreTap: () {
                            context.push(
                              GRouter.config.applicationRoutes.allPrograms,
                            );
                          },
                        ),
                        const SizedBox(height: 12),
                        SizedBox(
                          height: HomeSizes.sectionCardHeight,
                          // Desktop: the mouse drags the row too.
                          child: HorizontalMouseDrag(
                            child: ListView.separated(
                              scrollDirection: Axis.horizontal,
                              itemCount: programs.length,
                              separatorBuilder: (_, _) =>
                                  SizedBox(width: HomeSizes.sectionCardSpacing),
                              itemBuilder: (context, i) => SectionCard(
                                subject: programs[i],
                                onTap: () {
                                  context.push(
                                    '${GRouter.config.applicationRoutes.coursesBySubject}/${programs[i].id}/false',
                                  );
                                },
                              ),
                            ),
                          ),
                        ),
                        SizedBox(height: HomeSizes.sectionGap),
                      },
                      if (SubscriptionFeatureFlags.showPointsOfSale)
                        BlocBuilder<SalesPointsBloc, SalesPointsState>(
                          buildWhen: (p, c) =>
                              p.getSalesPointsStatus != c.getSalesPointsStatus,
                          builder: (context, state) {
                            return state.getSalesPointsStatus.isLoading &&
                                    state.salesPoints.isEmpty
                                ? const HomeSalesPointsSkeleton()
                                : state.salesPoints.isEmpty
                                ? SizedBox.shrink()
                                : Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      SectionHeader(
                                        title: 'نقاط البيع',
                                        onMoreTap: () {
                                          context.push(
                                            GRouter
                                                .config
                                                .applicationRoutes
                                                .pointsOfSale,
                                          );
                                        },
                                      ),
                                      20.verticalSpace,
                                      SizedBox(
                                        height: 140,
                                        child: ListView.separated(
                                          scrollDirection: Axis.horizontal,
                                          itemCount: min(
                                            3,
                                            state.salesPoints.length,
                                          ),
                                          separatorBuilder: (_, __) =>
                                              const SizedBox(width: 20),
                                          itemBuilder: (context, i) =>
                                              PointOfSaleCard(
                                                salePoint: state.salesPoints[i],
                                              ),
                                        ),
                                      ),
                                    ],
                                  );
                          },
                        ),
                      const SizedBox(height: 12),
                    ],
                  ),
                ),
              );
            },
          ),
          builder: (context, open, child) {
            return open ? SearchPageContent() : child!;
          },
        ),
      ),
    );
  }

  void _goToTeachers(BuildContext context) {
    context.push(GRouter.config.applicationRoutes.teachers);
  }
}

/// Reloads the student's home (content, courses, ads); completes when the
/// content arrived (true when it did). The desktop header's refresh button
/// and the pull-to-refresh wait on it.
Future<bool> refreshStudentHome(BuildContext context) async {
  final home = context.read<HomeBloc>();
  final done = home.stream
      .where((state) => !state.getHomeContent.isLoading)
      .first
      .timeout(const Duration(seconds: 30), onTimeout: () => home.state);
  home
    ..add(GetHomeContentEvent())
    ..add(GetMyActiveCourses())
    ..add(GetAdvertisementsEvent());
  if (!PaidContentPolicy.hidePaid) {
    context.read<BundlesBloc>().add(LoadHomeBundles());
  }
  final result = await done;
  // A failed reload kept the old content silently: say so.
  if (result.getHomeContent.isFailed) {
    showMessage(
      result.errorMessage.isEmpty
          ? 'تعذر تحديث الصفحة، حاول مرة أخرى'
          : result.errorMessage,
    );
  }
  return !result.getHomeContent.isFailed;
}
