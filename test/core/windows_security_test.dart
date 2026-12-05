import 'package:coursaty_student_and_teacher/core/security/windows_security.dart';
import 'package:coursaty_student_and_teacher/core/storage/prefs_repository.dart';
import 'package:flutter_test/flutter_test.dart';

class _Prefs implements PrefsRepository {
  _Prefs(this.token, this.isStudent, this.isGuest);

  @override
  final String? token;
  @override
  final bool isStudent;
  @override
  final bool isGuest;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

PrefsRepository prefs({
  String? token,
  bool student = true,
  bool guest = false,
}) => _Prefs(token, student, guest);

void main() {
  group('who is protected on Windows', () {
    test('students, guests and the sign-in pages are', () {
      expect(WindowsContentGuard.shouldProtect(prefs(token: 't')), isTrue);
      expect(
        WindowsContentGuard.shouldProtect(prefs(guest: true, student: false)),
        isTrue,
      );
      expect(WindowsContentGuard.shouldProtect(prefs()), isTrue);
    });

    test('a signed-in teacher is not', () {
      expect(
        WindowsContentGuard.shouldProtect(prefs(token: 't', student: false)),
        isFalse,
      );
    });
  });

  group('displays', () {
    test('one screen is fine', () {
      expect(
        DisplayState.fromMap({
          'activeDisplays': 1,
          'remoteSession': false,
        }).exposesContent,
        isFalse,
      );
    });

    test('a second screen, projector or remote session exposes content', () {
      expect(
        DisplayState.fromMap({
          'activeDisplays': 2,
          'remoteSession': false,
        }).exposesContent,
        isTrue,
      );
      expect(
        DisplayState.fromMap({
          'activeDisplays': 1,
          'remoteSession': true,
        }).exposesContent,
        isTrue,
      );
    });

    test('an unknown answer does not lock the student out', () {
      expect(
        DisplayState.fromMap({'activeDisplays': -1}).exposesContent,
        isFalse,
      );
    });
  });
}
