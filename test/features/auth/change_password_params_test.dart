import 'package:coursaty_student_and_teacher/features/auth/domain/use_case/change_password_usecase.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('change password sends the new password only', () {
    final data = ChangePasswordParams(newPassword: 'new-password-1').data;

    expect(data, {
      'newPassword': 'new-password-1',
      'confirmNewPassword': 'new-password-1',
    });
  });
}
