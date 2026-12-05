import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../../../../app/widgets/adaptive_card_row.dart';
import '../../../../../../app/widgets/interaction/app_pressable.dart';
import '../../../../../../app/widgets/skeleton/skeleton.dart';
import '../../../../../../core/common/constant/design/app_assets.dart';
import '../../../../../../core/routes/router.dart';
import '../../../../../../core/theme/app_colors.dart';
import '../../../../../courses/presentation/bloc/courses_bloc.dart';
import '../../../../../courses/presentation/widgets/course_card.dart';
import '../../../widgets/desktop_shell.dart';

/// Desktop home: shortcuts to the teacher's everyday actions.
class TeacherQuickActions extends StatelessWidget {
  const TeacherQuickActions({super.key});

  @override
  Widget build(BuildContext context) {
    final sections = TeacherSection.visible();
    void open(TeacherSection section) =>
        TeacherShellNavigation.requested.value = section;

    final actions = [
      (
        icon: Icons.add_circle_rounded,
        title: 'إضافة كورس',
        subtitle: 'أنشئ كورساً جديداً لمادة',
        color: Theme.of(context).colorScheme.primary,
        onTap: () =>
            context.push(GRouter.config.applicationRoutes.selectSubject),
      ),
      (
        icon: Icons.campaign_rounded,
        title: 'إرسال إشعار',
        subtitle: 'أعلِم طلابك بجديدك',
        color: AppColors.secondary,
        onTap: () =>
            context.push(GRouter.config.applicationRoutes.addNotification),
      ),
      if (sections.contains(TeacherSection.revenue))
        (
          icon: Icons.insights_rounded,
          title: 'إيراداتي',
          subtitle: 'تفاصيل الإيرادات والاشتراكات',
          color: const Color(0xFF2E7D6B),
          onTap: () => open(TeacherSection.revenue),
        ),
      (
        icon: Icons.school_rounded,
        title: 'جامعاتي',
        subtitle: 'الجامعات والكليات التي تدرّس فيها',
        color: const Color(0xFF4A6FA5),
        onTap: () => open(TeacherSection.affiliations),
      ),
    ];
    // All in one row when there is room; two per row otherwise.
    return LayoutBuilder(
      builder: (context, constraints) {
        final perRow = constraints.maxWidth >= 860 ? actions.length : 2;
        final width = (constraints.maxWidth - 12 * (perRow - 1)) / perRow;
        return Wrap(
          spacing: 12,
          runSpacing: 12,
          children: [
            for (final action in actions)
              SizedBox(
                width: width,
                child: _ActionTile(
                  icon: action.icon,
                  title: action.title,
                  subtitle: action.subtitle,
                  color: action.color,
                  onTap: action.onTap,
                ),
              ),
          ],
        );
      },
    );
  }
}

class _ActionTile extends StatelessWidget {
  const _ActionTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.color,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return AppPressable(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: scheme.surface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: color.withValues(alpha: 0.18)),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.04),
              blurRadius: 12,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Row(
          children: [
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(icon, color: color),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: GoogleFonts.cairo(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: scheme.onSurface,
                    ),
                  ),
                  Text(
                    subtitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: GoogleFonts.cairo(
                      fontSize: 12,
                      color: AppColors.greyDark,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Desktop home: the newest active courses, with a link to all of them.
class TeacherCoursesPreview extends StatelessWidget {
  const TeacherCoursesPreview({super.key, required this.onSeeAll});

  final VoidCallback onSeeAll;

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<CoursesBloc, CoursesState>(
      buildWhen: (p, c) =>
          p.teacherActiveCourses.paginationStatus !=
          c.teacherActiveCourses.paginationStatus,
      builder: (context, state) {
        // A copy: the saved lists must not change.
        final entries = [
          for (final year
              in state.teacherActiveCourses.items.firstOrNull?.years ??
                  const [])
            for (final course in year.courses ?? const [])
              (course: course, yearName: year.year?.name),
        ];
        if (entries.isEmpty) {
          // The courses come in their own (slower) request: until they
          // arrive the section shimmers instead of popping in later.
          final active = state.teacherActiveCourses;
          return active.isInitial || active.isLoading
              ? const _CoursesPreviewSkeleton()
              : const SizedBox.shrink();
        }
        final scheme = Theme.of(context).colorScheme;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    'كورساتي الفعّالة',
                    style: GoogleFonts.cairo(
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                      color: scheme.onSurface,
                    ),
                  ),
                ),
                TextButton.icon(
                  onPressed: onSeeAll,
                  icon: const Icon(Icons.arrow_forward_rounded, size: 18),
                  iconAlignment: IconAlignment.end,
                  label: Text(
                    'عرض الكل (${entries.length})',
                    style: GoogleFonts.cairo(fontWeight: FontWeight.w700),
                  ),
                ),
              ],
            ),
            // One full row of cards (as many as fit), no orphan.
            LayoutBuilder(
              builder: (context, constraints) => AdaptiveCardRow(
                height: 260,
                padding: const EdgeInsets.only(top: 6, bottom: 8),
                itemCount: entries.length.clamp(
                  0,
                  AdaptiveCardRow.desktopColumns(constraints.maxWidth, 300, 12),
                ),
                itemBuilder: (context, i) {
                  final (:course, :yearName) = entries[i];
                  return CourseCard(
                    title: course.name ?? '',
                    isFree: course.isFree ?? false,
                    imageUrl: course.imageUrl ?? '',
                    chips: [
                      if (!(course.isFree ?? false))
                        CourseChipData(
                          '+${course.studentsCount ?? 0} طالب',
                          AppAssets.iconUser,
                          iconColor: scheme.primary,
                        ),
                      if (yearName != null)
                        CourseChipData(
                          yearName,
                          AppAssets.iconLayers,
                          iconColor: AppColors.secondary,
                        ),
                      if (course.season?.name != null)
                        CourseChipData(
                          course.season!.name!,
                          AppAssets.iconDocument,
                          iconColor: scheme.primary,
                        ),
                    ],
                    onTap: () => context.push(
                      "${GRouter.config.applicationRoutes.teacherCourseDetails}/${course.id}",
                    ),
                  );
                },
              ),
            ),
          ],
        );
      },
    );
  }
}

/// [TeacherCoursesPreview] while the courses load: the title and one row of
/// course cards, the same sizes as the real ones.
class _CoursesPreviewSkeleton extends StatelessWidget {
  const _CoursesPreviewSkeleton();

  @override
  Widget build(BuildContext context) {
    return AppShimmer.ensure(
      context,
      Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 10),
            child: Align(
              alignment: AlignmentDirectional.centerStart,
              child: SkeletonText(fontSize: 18, width: 140),
            ),
          ),
          LayoutBuilder(
            builder: (context, constraints) => AdaptiveCardRow(
              height: 260,
              padding: const EdgeInsets.only(top: 6, bottom: 8),
              itemCount: AdaptiveCardRow.desktopColumns(
                constraints.maxWidth,
                300,
                12,
              ),
              itemBuilder: (_, _) => SkeletonCard(
                radius: 10,
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 15,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: SkeletonBox(
                        width: double.infinity,
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                    const SizedBox(height: 12),
                    const FractionallySizedBox(
                      widthFactor: 0.6,
                      child: SkeletonText(fontSize: 20),
                    ),
                    const SizedBox(height: 10),
                    const Row(
                      spacing: 10,
                      children: [
                        SkeletonChip(width: 64),
                        SkeletonChip(width: 80),
                        SkeletonChip(width: 64),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Desktop home's first load: the same layout as the loaded page.
class TeacherHomeDesktopSkeleton extends StatelessWidget {
  const TeacherHomeDesktopSkeleton({super.key, this.showEarnings = true});

  final bool showEarnings;

  @override
  Widget build(BuildContext context) {
    Widget box(double height, double radius) => SkeletonBox(
      height: height,
      width: double.infinity,
      borderRadius: BorderRadius.circular(radius),
    );
    Widget grid(int count, double height, double radius) => LayoutBuilder(
      builder: (context, constraints) {
        final perRow = constraints.maxWidth >= 860 ? count : 2;
        final width = (constraints.maxWidth - 12 * (perRow - 1)) / perRow;
        return Wrap(
          spacing: 12,
          runSpacing: 12,
          children: [
            for (var i = 0; i < count; i++)
              SizedBox(width: width, child: box(height, radius)),
          ],
        );
      },
    );
    return AppShimmer(
      child: SingleChildScrollView(
        physics: const NeverScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(20, 10, 20, 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (showEarnings) ...[box(118, 18), const SizedBox(height: 12)],
            grid(4, 96, 16),
            const SizedBox(height: 20),
            grid(4, 74, 16),
            const SizedBox(height: 22),
            const _CoursesPreviewSkeleton(),
          ],
        ),
      ),
    );
  }
}
