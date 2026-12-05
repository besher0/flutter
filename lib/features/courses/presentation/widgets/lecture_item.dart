import 'package:coursaty_student_and_teacher/app/widgets/tint_chip.dart';
import 'package:coursaty_student_and_teacher/core/platform/app_layout.dart';
import 'package:coursaty_student_and_teacher/core/platform/lesson_content_policy.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/utils/responsive_padding.dart';

class LectureItem extends StatelessWidget {
  const LectureItem({
    super.key,
    this.onEdit,
    this.onDelete,
    required this.lectureName,
    required this.index,
    this.trailing,
    this.videosCount,
    this.videosDurationSeconds,
  });

  /// Shown under the name as «4 فيديو» and the total length («1 ساعة و30 د»).
  final int? videosCount;
  final int? videosDurationSeconds;

  final Function()? onEdit, onDelete;

  /// Shown after the name, e.g. the downloads' "studied" badge.
  final Widget? trailing;
  final String lectureName;
  final int index;

  @override
  Widget build(BuildContext context) {
    // Desktop: a larger name and number (the card is taller there, see
    // `LectureGrid`).
    final wide = AppLayout.isWide(context);
    return Container(
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.08),
            spreadRadius: 0,
            blurRadius: 10.22,
            offset: Offset(0, 2.5),
          ),
        ],
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Theme.of(context).colorScheme.outline),
      ),
      child: Row(
        children: [
          IntrinsicWidth(
            child: Container(
              decoration: BoxDecoration(
                borderRadius: BorderRadiusDirectional.only(
                  topStart: Radius.circular(12),
                  bottomStart: Radius.circular(12),
                ),
                color: [
                  Theme.of(context).colorScheme.primary,
                  AppColors.secondary,
                ][index % 2],
              ),
              child: Center(
                child: Padding(
                  padding: wide
                      ? const EdgeInsets.symmetric(horizontal: 18)
                      : HWEdgeInsets.symmetric(horizontal: 12.0),
                  child: Text(
                    '${index + 1}',
                    style: GoogleFonts.cairo(
                      fontWeight: FontWeight.w800,
                      color: Theme.of(context).colorScheme.onPrimary,
                      fontSize: wide ? 22 : 16,
                    ),
                  ),
                ),
              ),
            ),
          ),
          SizedBox(width: wide ? 16 : 10),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.only(top: 6, bottom: 10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    lectureName,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: GoogleFonts.cairo(
                      fontSize: wide ? 19 : 16,
                      fontWeight: FontWeight.bold,
                      color: Theme.of(context).colorScheme.onSurface,
                    ),
                  ),
                  // Videos only (none for students on Windows).
                  if (LessonContentPolicy.videosAvailable) ...[
                    10.verticalSpace,
                    StudyStatsChips(
                      videosCount: videosCount,
                      durationSeconds: videosDurationSeconds,
                      isForVideoCard: false,
                    ),
                  ],
                ],
              ),
            ),
          ),
          if (trailing != null) ...[trailing!],
          if (onEdit != null) ...{
            IconButton(
              onPressed: onEdit,
              tooltip: 'تعديل',
              icon: Icon(
                Icons.edit_outlined,
                size: 22,
                color: Theme.of(context).colorScheme.primary,
              ),
            ),
          },
          if (onDelete != null) ...{
            IconButton(
              onPressed: onDelete,
              icon: Icon(Icons.delete, color: Colors.red),
            ),
          },
          10.horizontalSpace,
        ],
      ),
    );
  }
}
