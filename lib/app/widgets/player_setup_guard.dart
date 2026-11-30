import 'dart:async';

import 'package:better_player_plus/better_player_plus.dart';

import '../../services/crash_reporting.dart';

/// Runs a better_player call that loads a source ([BetterPlayerController.
/// setupDataSource], [BetterPlayerController.retryDataSource]) so none of its
/// failures escape as an uncaught error.
///
/// ⚠️ better_player starts work it never awaits: the constructor calls
/// `setupDataSource` without awaiting it (a source that cannot load, e.g.
/// «Source error» on a dropped connection, then surfaced as an uncaught
/// `PlatformException(VideoError)`), and for HLS it reads and parses the
/// master playlist in the background (an empty or cut playlist threw a
/// `RangeError` from its parser). Crashlytics reported both as fatal although
/// the player already shows the failure (an exception event, which the
/// player widgets handle). Here the call's own failure goes to the returned
/// future and the background ones are recorded as non-fatal.
Future<void> guardPlayerCall(
  Future<void> Function() call, {
  required String reason,
}) {
  final result = Completer<void>();
  runZonedGuarded(
    () {
      call().then(
        (_) {
          if (!result.isCompleted) result.complete();
        },
        onError: (Object error, StackTrace stack) {
          if (!result.isCompleted) result.completeError(error, stack);
        },
      );
    },
    (error, stack) => CrashReporting.recordError(
      error,
      stack,
      reason: '$reason (background)',
    ),
  );
  return result.future;
}

/// [guardPlayerCall] for a source the caller does not wait for: a failure is
/// recorded (non-fatal); the player reports it to the user by itself.
void startPlayerSource(
  BetterPlayerController controller,
  BetterPlayerDataSource source, {
  required String reason,
}) {
  unawaited(
    guardPlayerCall(
      () => controller.setupDataSource(source),
      reason: reason,
    ).catchError(
      (Object error, StackTrace stack) =>
          CrashReporting.recordError(error, stack, reason: reason),
    ),
  );
}
