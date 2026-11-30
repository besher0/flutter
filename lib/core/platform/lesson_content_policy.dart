import 'package:get_it/get_it.dart';

import '../storage/prefs_repository.dart';
import 'app_platform.dart';

/// What a lesson offers on this device.
///
/// The Windows app shows students and guests a lesson's files only: no
/// videos (the lesson request is the desktop one, the server never reads
/// them; no video tab, count or duration) and no quizzes (no quiz tab or
/// count). Teachers keep everything on Windows (they manage it there).
abstract final class LessonContentPolicy {
  static bool get videosAvailable =>
      // The phones never ask the account (nothing to read before sign-in).
      !AppPlatform.isWindows ||
      videosAvailableFor(
        windows: true,
        student: GetIt.I<PrefsRepository>().isStudent,
      );

  /// Quizzes follow the same rule as the videos (files only on Windows
  /// for students and guests).
  static bool get quizzesAvailable => videosAvailable;

  static bool videosAvailableFor({
    required bool windows,
    required bool student,
  }) => !(windows && student);
}
