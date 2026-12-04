import 'package:coursaty_student_and_teacher/features/courses/data/model/lecture_details_model.dart';

/// The add/edit video page a running (or paused) upload was started from,
/// so the teacher can get back to it from anywhere
/// (`CourseContentManagementBloc.uploadOrigin`).
///
/// ⚠️ Only one video uploads at a time (the bloc holds one file). Another
/// video's page must leave that upload alone: opening it used to cancel the
/// upload (it reset the chosen file), and saving there would have attached
/// the uploading file to the wrong video.
class VideoUploadOrigin {
  const VideoUploadOrigin({
    required this.lectureId,
    required this.courseId,
    this.video,
    this.preferredResolution = '720p',
  });

  final String lectureId;
  final String courseId;

  /// The edited video; null for a new one.
  final Video? video;
  final String preferredResolution;

  String? get videoId => video?.id;

  /// Whether the page for [videoId] (null: a new video) in [lectureId] is
  /// the one this upload belongs to.
  bool isPageOf({required String lectureId, required String? videoId}) =>
      this.lectureId == lectureId && this.videoId == videoId;
}
