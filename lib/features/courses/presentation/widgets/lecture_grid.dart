import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';

import '../../../../app/widgets/adaptive_card_row.dart';
import '../../../../core/platform/app_layout.dart';
import '../../../../core/platform/lesson_content_policy.dart';

/// A course's lessons (student, online and downloaded). The phone keeps its
/// single column sized by [phoneAspectRatio]; a wide desktop window gets a
/// grid of cards at least 340 px wide and of a fixed height, like the
/// teacher's (one column by aspect ratio made each card ~270 px tall there).
class LectureGrid extends StatelessWidget {
  const LectureGrid({
    super.key,
    required this.itemCount,
    required this.itemBuilder,
    required this.phoneAspectRatio,
  });

  final int itemCount;
  final IndexedWidgetBuilder itemBuilder;
  final double phoneAspectRatio;

  /// Name and the video chips; the name alone where there are no videos.
  static double get desktopCardHeight =>
      LessonContentPolicy.videosAvailable ? 128 : 100;

  @override
  Widget build(BuildContext context) {
    const padding = EdgeInsets.all(16);
    if (!AppLayout.isWide(context)) {
      return GridView.count(
        crossAxisCount: 1,
        childAspectRatio: phoneAspectRatio,
        mainAxisSpacing: 15.h,
        crossAxisSpacing: 15.w,
        padding: padding,
        children: List.generate(itemCount, (i) => itemBuilder(context, i)),
      );
    }
    const spacing = 12.0;
    return LayoutBuilder(
      builder: (context, constraints) => GridView.builder(
        padding: padding,
        gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: AdaptiveCardRow.desktopColumns(
            constraints.maxWidth - padding.horizontal,
            // A tablet held upright (about 800 wide) still gets two.
            AppLayout.isTablet ? 340 : 400,
            spacing,
          ),
          mainAxisExtent: desktopCardHeight,
          mainAxisSpacing: spacing,
          crossAxisSpacing: spacing,
        ),
        itemCount: itemCount,
        itemBuilder: itemBuilder,
      ),
    );
  }
}
