import 'dart:async';

import 'package:coursaty_student_and_teacher/app/widgets/player_setup_guard.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('the call result comes back to the caller', () async {
    await expectLater(guardPlayerCall(() async {}, reason: 'test'), completes);
    await expectLater(
      guardPlayerCall(
        () async => throw StateError('source error'),
        reason: 'test',
      ),
      throwsA(isA<StateError>()),
    );
  });

  test('work the call starts without awaiting it stays inside', () async {
    // Like better_player's master playlist read: started, never awaited.
    Object? escaped;
    await runZonedGuarded(() async {
      await guardPlayerCall(() async {
        unawaited(
          Future<void>.delayed(
            Duration.zero,
            () => throw RangeError('empty playlist'),
          ),
        );
      }, reason: 'test');
      await Future<void>.delayed(const Duration(milliseconds: 20));
    }, (error, _) => escaped = error);
    expect(escaped, isNull);
  });
}
