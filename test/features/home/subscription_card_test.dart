import 'package:coursaty_student_and_teacher/app/widgets/adaptive_card_row.dart';
import 'package:coursaty_student_and_teacher/core/common/constant/design/app_assets.dart';
import 'package:coursaty_student_and_teacher/features/courses/presentation/widgets/course_card.dart';
import 'package:coursaty_student_and_teacher/features/home/presentation/pages/subscriptions_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';

const _item = SubscriptionCardItem(
  title: 'التشريح العام',
  ratingText: '4.5',
  semester: 'الفصل الأول',
  yearText: 'السنة الثالثة',
  mentorText: 'أ. أحمد',
  subscribedAtText: '1/12/2026',
  expiresAtText: '1/6/2027',
  expiredCoverUrl: '',
  activeCoverUrl: '',
);

Widget _app(Widget child) => ScreenUtilInit(
  designSize: const Size(375, 812),
  builder: (_, _) => MaterialApp(
    home: Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(body: child),
    ),
  ),
);

void main() {
  for (final width in [343.0, 520.0]) {
    testWidgets('a subscription cover is 2:1 at width $width', (tester) async {
      tester.view.physicalSize = const Size(1200, 1600);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        _app(
          Align(
            alignment: Alignment.topCenter,
            child: SizedBox(
              width: width,
              child: SubscriptionCourseCard(
                item: _item,
                isExpired: true,
                onTap: () {},
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      expect(tester.takeException(), isNull);
      final cover = tester.getSize(find.byType(AspectRatio).first);
      expect(cover.width, width - 32); // padding 15 + border 1, each side
      expect(cover.width / cover.height, closeTo(2, 0.01));
      // «منتهية» sits in the middle of the cover at any width.
      final label = tester.getCenter(find.text('منتهية'));
      final box = tester.getRect(find.byType(AspectRatio).first);
      expect((label - box.center).distance, lessThan(1));
    });
  }

  testWidgets('a course card height keeps a 2:1 cover', (tester) async {
    tester.view.physicalSize = const Size(1200, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    const width = 420.0;
    await tester.pumpWidget(
      _app(
        Align(
          alignment: Alignment.topCenter,
          child: SizedBox(
            width: width,
            height: CourseCard.heightForWidth(width),
            child: CourseCard(
              title: 'التشريح العام',
              imageUrl: '',
              chips: [
                CourseChipData(
                  '+12 طالب',
                  AppAssets.iconUser,
                  iconColor: Colors.teal,
                ),
              ],
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    expect(tester.takeException(), isNull);
    final image = tester.getSize(find.byType(ClipRRect).first);
    expect(image.width / image.height, closeTo(2, 0.15));
  });

  test('wide rows size cards from their width', () {
    final row = AdaptiveCardRow(
      itemCount: 0,
      itemBuilder: (_, _) => const SizedBox(),
      height: 260,
      cardHeightForWidth: CourseCard.heightForWidth,
    );
    expect(row.cardHeightForWidth!(420), CourseCard.heightForWidth(420));
  });
}
