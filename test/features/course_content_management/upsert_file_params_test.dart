import 'package:coursaty_student_and_teacher/features/course_content_management/domain/usecases/upsert_file_usecase.dart';
import 'package:flutter_test/flutter_test.dart';

/// With file protection on the server, the app never has a file's stored
/// link: an edit (name, free) must not send an empty one in its place.
void main() {
  test('an edit without a new upload sends no file link', () {
    final params = UpsertFileParams(
      fileId: 'f1',
      fileName: 'ملف',
      isFree: true,
    );
    expect(params.data, isNot(contains('fileUrl')));
    params.fileUrl = '';
    expect(params.data, isNot(contains('fileUrl')));
  });

  test('a new upload sends its link', () {
    final params = UpsertFileParams(fileName: 'ملف', isFree: false)
      ..fileUrl = 'https://cdn.example/uploads/files/a.pdf';
    expect(params.data['fileUrl'], 'https://cdn.example/uploads/files/a.pdf');
  });
}
