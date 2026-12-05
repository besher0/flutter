import 'package:coursaty_student_and_teacher/core/enums/request_status.dart';
import 'package:coursaty_student_and_teacher/features/auth/presentation/widgets/university_data_check.dart';
import 'package:flutter_test/flutter_test.dart';

AcademicChoice _choice(Status status, List<String> ids, [String chosen = '']) =>
    AcademicChoice(status: status, ids: ids, chosen: chosen);

String? _check({
  bool teacher = false,
  AcademicChoice? university,
  AcademicChoice? college,
  AcademicChoice? department,
  AcademicChoice? year,
}) => missingUniversityData(
  isForTeacher: teacher,
  university: university ?? _choice(Status.loaded, ['u1'], 'u1'),
  college: college ?? _choice(Status.loaded, ['c1'], 'c1'),
  department: department ?? _choice(Status.loaded, const []),
  year: year ?? _choice(Status.loaded, ['y1'], 'y1'),
);

void main() {
  test('complete data passes (a college without departments too)', () {
    expect(_check(), isNull);
    expect(_check(department: _choice(Status.loaded, ['d1'], 'd1')), isNull);
  });

  test('lists still loading or failed never let the student through', () {
    // The reported bug: the universities had not loaded, so the step showed
    // no field to validate.
    expect(_check(university: _choice(Status.loading, const [])), isNotNull);
    expect(_check(university: _choice(Status.failure, const [])), isNotNull);
    expect(_check(college: _choice(Status.init, const [])), 'اختر الكلية');
    expect(_check(college: _choice(Status.loading, const [])), isNotNull);
    expect(_check(department: _choice(Status.loading, const [])), isNotNull);
    expect(_check(year: _choice(Status.failure, const [])), isNotNull);
    expect(_check(year: _choice(Status.init, const [])), 'اختر السنة');
  });

  test('every choice is required, in order', () {
    expect(_check(university: _choice(Status.loaded, ['u1'])), 'اختر الجامعة');
    expect(_check(college: _choice(Status.loaded, ['c1'])), 'اختر الكلية');
    expect(_check(department: _choice(Status.loaded, ['d1'])), 'اختر القسم');
    expect(_check(year: _choice(Status.loaded, ['y1'])), 'اختر السنة');
  });

  test('a choice left from another university or college does not count', () {
    expect(
      _check(college: _choice(Status.loaded, ['c2'], 'c1')),
      'اختر الكلية',
    );
    expect(_check(year: _choice(Status.loaded, ['y2'], 'y1')), 'اختر السنة');
  });

  test('teachers need no year', () {
    expect(_check(teacher: true, year: _choice(Status.init, const [])), isNull);
    expect(
      _check(teacher: true, college: _choice(Status.loaded, ['c1'])),
      'اختر الكلية',
    );
  });
}
