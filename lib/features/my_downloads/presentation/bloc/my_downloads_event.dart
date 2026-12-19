part of 'my_downloads_bloc.dart';

sealed class MyDownloadsEvent {}

class SaveReferenceOfDownloadedFile extends MyDownloadsEvent {
  final String fileUrl, localFilePath, courseId;
  final String? lectureId;
  final CourseDetailsModel? courseDetailsModel;
  final LectureDetailsModel? lectureDetailsModel;

  SaveReferenceOfDownloadedFile({
    required this.courseId,
    required this.fileUrl,
    required this.localFilePath,
    this.lectureId,
    this.courseDetailsModel,
    this.lectureDetailsModel,
  });
}

class DeleteReferenceOfDownloadedFile extends MyDownloadsEvent {
  final String fileUrl;

  DeleteReferenceOfDownloadedFile({required this.fileUrl});
}

class SaveCoursesInLocalEvent extends MyDownloadsEvent {
  final List<CourseModel> courses;

  SaveCoursesInLocalEvent(this.courses);
}

class SaveCourseDetailsInLocalEvent extends MyDownloadsEvent {
  final CourseDetailsModel courseDetailsModel;

  SaveCourseDetailsInLocalEvent({required this.courseDetailsModel});
}

class SaveLectureDetailsInLocalEvent extends MyDownloadsEvent {
  final LectureDetailsModel lectureDetailsModel;
  final String courseId;

  SaveLectureDetailsInLocalEvent({
    required this.lectureDetailsModel,
    required this.courseId,
  });
}

class DeleteEveryThingRelatedToCourse extends MyDownloadsEvent {
  final String courseId;

  DeleteEveryThingRelatedToCourse(this.courseId);
}

class DeleteCoursesWhichAreInActive extends MyDownloadsEvent {
  final List<CourseModel> courses;

  DeleteCoursesWhichAreInActive(this.courses);
}

class DeleteCoursesWhichAreExpired extends MyDownloadsEvent {}

/// Binds the downloads to the signed-in account. Dispatched after login and
/// at start-up; a different account removes the previous account's content.
class SyncDownloadsOwner extends MyDownloadsEvent {
  final String userId;

  SyncDownloadsOwner(this.userId);
}

/// Re-keys old lecture file downloads by file id and encrypts plain ones.
class MigrateLectureFileDownloads extends MyDownloadsEvent {}

/// A teacher can replace a video's file: the video keeps its id but the
/// server raises its content version. Downloads with an older version are
/// deleted and downloaded again at the same quality; downloads of deleted
/// videos are removed.
///
/// [serverVersions]: versions already known (a lecture just loaded online);
/// without them the server is asked for every downloaded video.
class RefreshReplacedVideos extends MyDownloadsEvent {
  final Map<String, int>? serverVersions;

  RefreshReplacedVideos({this.serverVersions});
}
