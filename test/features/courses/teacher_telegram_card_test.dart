import 'package:coursaty_student_and_teacher/features/courses/presentation/widgets/teacher_telegram_card.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  for (final width in [320.0, 430.0]) {
    testWidgets('fits at ${width.toInt()} px with a long name and username', (
      tester,
    ) async {
      tester.view.physicalSize = Size(width, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        const MaterialApp(
          home: Directionality(
            textDirection: TextDirection.rtl,
            child: Scaffold(
              body: Padding(
                padding: EdgeInsets.all(16),
                child: TeacherTelegramCard(
                  username: 'a_very_long_teacher_username_32',
                  teacherName: 'محمد عبد الرحمن الأحمد الطويل جداً',
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 100));
      expect(tester.takeException(), isNull);
      expect(find.text('@a_very_long_teacher_username_32'), findsOneWidget);
      expect(find.byIcon(Icons.send_rounded), findsWidgets);
    });
  }
}
