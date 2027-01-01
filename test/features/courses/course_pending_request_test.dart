import 'package:coursaty_student_and_teacher/features/courses/data/model/course_details_model.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('Course.hasPendingRequest', () {
    test('is true when the server sends a pending request', () {
      final course = Course.fromJson({
        'id': 'c1',
        'pendingRequest': {'id': 'r1', 'createdAt': '2027-01-01T10:00:00Z'},
      });
      expect(course.hasPendingRequest, isTrue);
    });

    test('is false without one and from an older server', () {
      expect(
        Course.fromJson({'id': 'c1', 'pendingRequest': null}).hasPendingRequest,
        isFalse,
      );
      expect(Course.fromJson({'id': 'c1'}).hasPendingRequest, isFalse);
    });

    test('survives a save and reload (downloads keep toJson)', () {
      final saved = Course.fromJson({
        'id': 'c1',
        'pendingRequest': {'id': 'r1'},
      }).toJson();
      expect(Course.fromJson(saved).hasPendingRequest, isTrue);
    });
  });
}
