import 'package:coursaty_student_and_teacher/app/widgets/interaction/app_pressable.dart';
import 'package:coursaty_student_and_teacher/core/platform/app_layout.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../../app/widgets/chip_widget.dart';
import 'free_course_badge.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../app/widgets/skeleton/skeleton.dart';

class CourseCard extends StatelessWidget {
  const CourseCard({
    super.key,
    required this.title,
    required this.imageUrl,
    this.chips = const [],
    this.onTap,
    this.footer,
    this.height,
    this.makeScaleEffectLight = false,
    this.isFree = false,
  });

  /// Shows the «مجاني» chip last among the chips.
  final bool isFree;

  /// The cover's width / height (course pictures are made about 2:1, as the
  /// course page shows them).
  static const double coverAspect = 2;

  /// A card's height without its cover: padding, title and one row of chips.
  static const double textHeight = 108;

  /// The height that gives a card of [width] (with chips) a
  /// [coverAspect] cover; the cover fills what the text leaves.
  static double heightForWidth(double width) =>
      (width - 20) / coverAspect + textHeight;

  final double? height;
  final String title;
  final String imageUrl;
  final List<CourseChipData> chips;
  final VoidCallback? onTap;
  final Widget? footer;
  final bool makeScaleEffectLight;

  @override
  Widget build(BuildContext context) {
    return AppPressable(
      borderRadius: BorderRadius.circular(10),
      makeScaleEffectLight: makeScaleEffectLight,
      onTap: onTap,
      child: Container(
        width: AppLayout.courseCardWidth,
        height: height,
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 15),
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.surface,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: Theme.of(context).colorScheme.outline,
            width: 0.85,
          ),
          boxShadow: [AppColors.cardShadow],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Expanded(
              child: ClipRRect(
                borderRadius: BorderRadius.circular(10),
                child: CachedNetworkImage(
                  imageUrl: imageUrl,
                  width: 1.sw,
                  fit: BoxFit.cover,
                  placeholder: (_, __) => ImageSkeleton(
                    width: 1.sw,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  errorWidget: (_, __, ___) => _placeholder(),
                ),
              ),
            ),
            const SizedBox(height: 10),
            Text(
              title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: GoogleFonts.cairo(
                fontSize: 20,
                fontWeight: FontWeight.w700,
                color: Theme.of(context).colorScheme.onSurface,
                height: 1.4,
              ),
              textAlign: TextAlign.end,
            ),
            if (chips.isNotEmpty || isFree) ...[
              const SizedBox(height: 10),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                // Room for the free chip's glow.
                clipBehavior: Clip.none,
                child: Row(
                  spacing: 10,
                  children: [
                    for (final c in chips)
                      ChipWidget(
                        text: c.text,
                        iconPath: c.iconPath,
                        iconColor: c.iconColor,
                      ),
                    if (isFree) const FreeCourseChip(),
                  ],
                ),
              ),
            ],
            ?footer,
          ],
        ),
      ),
    );
  }

  Widget _placeholder() => Container(
    height: 83,
    decoration: BoxDecoration(
      color: AppColors.primaryLightTrack,
      borderRadius: BorderRadius.circular(10),
    ),
    child: Icon(Icons.image_outlined, color: AppColors.greyNormal, size: 40),
  );
}

class CourseChipData {
  const CourseChipData(this.text, this.iconPath, {required this.iconColor});

  final String text;
  final String iconPath;
  final Color iconColor;
}
