import 'package:coursaty_student_and_teacher/app/widgets/adaptive_card_row.dart';
import 'package:coursaty_student_and_teacher/core/platform/lesson_content_policy.dart';
import 'package:coursaty_student_and_teacher/features/home/presentation/widgets/bottom_nav_bar.dart';
import 'package:coursaty_student_and_teacher/features/home/presentation/widgets/desktop_shell.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('home and courses keep the phone tab indexes', () {
    final sections = TeacherSection.visible(hidePaid: false);
    expect(sections.indexOf(TeacherSection.home), 0);
    expect(sections.indexOf(TeacherSection.courses), 1);
    expect(sections, contains(TeacherSection.notifications));
  });

  test('revenue and withdrawals hide with the paid content', () {
    final sections = TeacherSection.visible(hidePaid: true);
    expect(sections, isNot(contains(TeacherSection.revenue)));
    expect(sections, isNot(contains(TeacherSection.withdrawals)));
    expect(sections, contains(TeacherSection.affiliations));
  });

  test('desktop card grid: as many columns as fit, at least one', () {
    expect(AdaptiveCardRow.desktopColumns(1060, 300, 12), 3);
    expect(AdaptiveCardRow.desktopColumns(700, 300, 12), 2);
    expect(AdaptiveCardRow.desktopColumns(250, 300, 12), 1);
    expect(AdaptiveCardRow.desktopColumns(double.infinity, 300, 12), 1);
  });

  test('student sections start with the phone tabs, in the same order', () {
    for (final hidePaid in [false, true]) {
      final tabs = studentTabs(hidePaid: hidePaid);
      final sections = StudentSection.visible(hidePaid: hidePaid, guest: false);
      for (var i = 0; i < tabs.length; i++) {
        expect(sections[i].name, tabs[i].name, reason: 'hidePaid $hidePaid');
      }
    }
  });

  test('student sections: bundles and subscriptions hide with paid content, '
      'guests have no notifications', () {
    expect(
      StudentSection.visible(hidePaid: true, guest: false),
      isNot(contains(StudentSection.subscriptions)),
    );
    expect(
      StudentSection.visible(hidePaid: true, guest: false),
      isNot(contains(StudentSection.bundles)),
    );
    expect(
      StudentSection.visible(hidePaid: false, guest: false).take(4),
      [
        StudentSection.home,
        StudentSection.courses,
        StudentSection.bundles,
        StudentSection.subscriptions,
      ],
    );
    expect(
      StudentSection.visible(hidePaid: false, guest: true),
      isNot(contains(StudentSection.notifications)),
    );
    expect(
      StudentSection.visible(hidePaid: false, guest: false),
      contains(StudentSection.notifications),
    );
  });

  test('no lesson videos for students on Windows only', () {
    expect(
      LessonContentPolicy.videosAvailableFor(windows: true, student: true),
      isFalse,
    );
    expect(
      LessonContentPolicy.videosAvailableFor(windows: true, student: false),
      isTrue,
    );
    expect(
      LessonContentPolicy.videosAvailableFor(windows: false, student: true),
      isTrue,
    );
  });
}
