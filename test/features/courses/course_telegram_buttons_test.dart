import 'package:coursaty_student_and_teacher/features/courses/presentation/widgets/course_telegram_buttons.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  Future<void> pump(WidgetTester tester, double width, Widget child) async {
    tester.view.physicalSize = Size(width, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        home: Directionality(
          textDirection: TextDirection.rtl,
          child: Scaffold(
            body: Padding(padding: const EdgeInsets.all(16), child: child),
          ),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 100));
  }

  for (final width in [320.0, 430.0]) {
    testWidgets('both buttons share one line at ${width.toInt()} px', (
      tester,
    ) async {
      await pump(
        tester,
        width,
        CourseTelegramButtons(
          teacher: const TeacherTelegramButton(
            username: 'a_very_long_teacher_username_32',
          ),
          group: DiscussionGroupButton(
            isPublic: false,
            locked: true,
            onTap: () {},
          ),
        ),
      );
      expect(tester.takeException(), isNull);
      final teacher = tester.getRect(find.byType(TeacherTelegramButton));
      final group = tester.getRect(find.byType(DiscussionGroupButton));
      expect(teacher.top, group.top);
      expect(teacher.height, group.height);
      expect(teacher.width, closeTo(group.width, 0.5));
      // RTL: the teacher's button comes first, on the right.
      expect(teacher.left, greaterThan(group.left));
      expect(find.text('@a_very_long_teacher_username_32'), findsOneWidget);
      expect(find.text('للمشتركين فقط'), findsOneWidget);
      expect(find.byIcon(Icons.lock_rounded), findsOneWidget);
    });
  }

  testWidgets('one button alone takes the whole line', (tester) async {
    await pump(
      tester,
      400,
      CourseTelegramButtons(
        group: DiscussionGroupButton(
          isPublic: true,
          locked: false,
          onTap: () {},
        ),
      ),
    );
    expect(tester.takeException(), isNull);
    expect(tester.getSize(find.byType(DiscussionGroupButton)).width, 368);
    expect(find.text('متاح للجميع'), findsOneWidget);
    expect(find.byIcon(Icons.lock_rounded), findsNothing);
  });

  testWidgets('nothing when there is neither', (tester) async {
    await pump(tester, 400, const CourseTelegramButtons());
    expect(find.byType(TelegramActionButton), findsNothing);
  });
}
