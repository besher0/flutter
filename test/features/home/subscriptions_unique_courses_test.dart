import 'package:coursaty_student_and_teacher/features/courses/data/model/course_model.dart';
import 'package:coursaty_student_and_teacher/features/home/presentation/pages/subscriptions_screen.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('a course from a bundle and bought alone is listed once', () {
    final courses = [
      CourseModel(id: 'a', name: 'برمجة 1'),
      CourseModel(id: 'b', name: 'برمجة 2'),
      CourseModel(id: 'a', name: 'برمجة 1'),
    ];
    expect(uniqueCourses(courses).map((c) => c.id), ['a', 'b']);
  });
}
