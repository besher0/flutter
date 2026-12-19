import 'package:coursaty_student_and_teacher/core/storage/prefs_repository.dart';
import 'package:coursaty_student_and_teacher/features/courses/data/model/course_details_model.dart'
    as cd;
import 'package:coursaty_student_and_teacher/features/courses/data/model/lecture_details_model.dart'
    as ld;
import 'package:coursaty_student_and_teacher/features/my_downloads/data/models/secure_video_models.dart';
import 'package:coursaty_student_and_teacher/features/my_downloads/data/services/encrypted_hls_download_service.dart';
import 'package:coursaty_student_and_teacher/features/my_downloads/presentation/bloc/downloading_media/downloading_media_bloc.dart';
import 'package:coursaty_student_and_teacher/features/my_downloads/presentation/bloc/my_downloads_bloc.dart';
import 'package:coursaty_student_and_teacher/features/my_downloads/presentation/bloc/my_downloads_state.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hydrated_bloc/hydrated_bloc.dart';

/// A teacher replaced a video's file: same id, higher content version.
void main() {
  late List<DownloadFileEvent> redownloads;
  late Map<String, int> serverVersions;
  late Set<String> serverDeleted;

  setUp(() {
    HydratedBloc.storage = _MemoryStorage();
    redownloads = [];
    serverVersions = {};
    serverDeleted = {};
    MyDownloadsBloc.isOffline = () async => false;
    MyDownloadsBloc.isDownloading = (_) => false;
    MyDownloadsBloc.redownload = redownloads.add;
    MyDownloadsBloc.notify = (_) {};
    MyDownloadsBloc.fetchVideoVersions = (ids) async =>
        (versions: serverVersions, deleted: serverDeleted);
  });

  Future<void> settle() async {
    for (var i = 0; i < 5; i++) {
      await Future<void>.delayed(Duration.zero);
    }
  }

  MyDownloadsState downloaded(List<String> videoIds) => MyDownloadsState(
    ownerUserId: 'user-1',
    urlToFileReferences: {
      for (final id in videoIds) id: 'secure-hls://$id',
    },
    courseIdToCourseDetailsReferences: {
      'course-1': cd.CourseDetailsModel(
        course: cd.Course(id: 'course-1'),
        lectures: [cd.Lecture(id: 'lecture-1')],
      ),
    },
    lectureIdToLectureDetailsReferences: {
      'lecture-1': ld.LectureDetailsModel(
        lecture: ld.Lecture(id: 'lecture-1'),
        videos: [
          for (final id in videoIds)
            ld.Video(id: id, lectureId: 'lecture-1', videoName: 'Video $id'),
        ],
      ),
    },
  );

  test('a replaced video is deleted and downloaded again at its quality', () async {
    final downloads = _FakeDownloadService({'v1': 1, 'v2': 2});
    final bloc = MyDownloadsBloc(_Prefs(), downloads);
    await settle();
    bloc.emit(downloaded(['v1', 'v2']));
    serverVersions = {'v1': 2, 'v2': 2};

    bloc.add(RefreshReplacedVideos());
    await settle();

    expect(downloads.deleted, ['v1']);
    expect(bloc.state.urlToFileReferences.keys, ['v2']);
    expect(redownloads, hasLength(1));
    final event = redownloads.single;
    expect(event.fileUrl, 'v1');
    expect(event.fileType, 'video');
    expect(event.quality, '480p');
    expect(event.courseId, 'course-1');
    expect(event.lectureId, 'lecture-1');
    expect(event.lectureDetailsModel?.lecture?.id, 'lecture-1');
    expect(event.courseDetailsModel?.course?.id, 'course-1');
    await bloc.close();
  });

  test('versions from a lecture loaded online need no server call', () async {
    final downloads = _FakeDownloadService({'v1': 1});
    final bloc = MyDownloadsBloc(_Prefs(), downloads);
    await settle();
    bloc.emit(downloaded(['v1']));
    var called = false;
    MyDownloadsBloc.fetchVideoVersions = (ids) async {
      called = true;
      return (versions: <String, int>{}, deleted: <String>{});
    };

    bloc.add(RefreshReplacedVideos(serverVersions: {'v1': 3}));
    await settle();

    expect(called, isFalse);
    expect(downloads.deleted, ['v1']);
    expect(redownloads.single.fileUrl, 'v1');
    await bloc.close();
  });

  test('an up-to-date download stays; a deleted video is removed', () async {
    final downloads = _FakeDownloadService({'v1': 2, 'v2': 1});
    final bloc = MyDownloadsBloc(_Prefs(), downloads);
    await settle();
    bloc.emit(downloaded(['v1', 'v2']));
    serverVersions = {'v1': 2};
    serverDeleted = {'v2'};

    bloc.add(RefreshReplacedVideos());
    await settle();

    expect(downloads.deleted, ['v2']);
    expect(bloc.state.urlToFileReferences.keys, ['v1']);
    expect(redownloads, isEmpty);
    await bloc.close();
  });

  test('nothing happens offline', () async {
    final downloads = _FakeDownloadService({'v1': 1});
    final bloc = MyDownloadsBloc(_Prefs(), downloads);
    await settle();
    bloc.emit(downloaded(['v1']));
    serverVersions = {'v1': 5};
    MyDownloadsBloc.isOffline = () async => true;

    bloc.add(RefreshReplacedVideos());
    await settle();

    expect(downloads.deleted, isEmpty);
    expect(redownloads, isEmpty);
    await bloc.close();
  });
}

class _FakeManifest implements DownloadedVideoManifest {
  _FakeManifest(this.videoId, this.contentVersion);

  @override
  final String videoId;
  @override
  final int contentVersion;
  @override
  String get courseId => 'course-1';
  @override
  String get lectureId => 'lecture-1';

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeDownloadService implements EncryptedHlsDownloadService {
  _FakeDownloadService(this.localVersions);

  final Map<String, int> localVersions;
  final deleted = <String>[];

  @override
  Future<DownloadedVideoManifest?> loadManifest(String videoId) async {
    final version = localVersions[videoId];
    return version == null ? null : _FakeManifest(videoId, version);
  }

  @override
  Future<void> deleteVideo(String videoId) async => deleted.add(videoId);

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Prefs implements PrefsRepository {
  @override
  String? get userId => 'user-1';

  @override
  String? get token => 'token';

  @override
  bool get isGuest => false;

  @override
  bool get isTeacher => false;

  @override
  String? getQuality(String videoUrl) => '480p';

  @override
  Future<bool> removeQuality(String videoUrl) async => true;

  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

class _MemoryStorage implements Storage {
  final _values = <String, dynamic>{};

  @override
  dynamic read(String key) => _values[key];

  @override
  Future<void> write(String key, dynamic value) async => _values[key] = value;

  @override
  Future<void> delete(String key) async => _values.remove(key);

  @override
  Future<void> clear() async => _values.clear();

  @override
  Future<void> close() async {}
}
