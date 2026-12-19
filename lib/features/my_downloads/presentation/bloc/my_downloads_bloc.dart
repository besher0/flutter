import 'dart:async';
import 'dart:io';

import 'package:bloc/bloc.dart';
import 'package:coursaty_student_and_teacher/core/common/helper/helper_functions.dart';
import 'package:coursaty_student_and_teacher/core/storage/prefs_repository.dart';
import 'package:coursaty_student_and_teacher/features/courses/data/model/course_details_model.dart';
import 'package:coursaty_student_and_teacher/features/courses/data/model/course_model.dart';
import 'package:coursaty_student_and_teacher/features/courses/data/model/lecture_details_model.dart'
    hide Lecture;
import 'package:coursaty_student_and_teacher/features/my_downloads/data/services/downloaded_course_expiry.dart';
import 'package:coursaty_student_and_teacher/core/common/helper/show_message.dart';
import 'package:coursaty_student_and_teacher/features/my_downloads/data/services/encrypted_hls_download_service.dart';
import 'package:coursaty_student_and_teacher/features/my_downloads/data/services/video_access_service.dart';
import 'package:coursaty_student_and_teacher/features/my_downloads/data/services/secure_file_store.dart';
import 'package:coursaty_student_and_teacher/features/my_downloads/presentation/bloc/downloading_media/downloading_media_bloc.dart';
import 'package:flutter/cupertino.dart';
import 'package:get_it/get_it.dart';
import 'package:injectable/injectable.dart';
import 'package:hydrated_bloc/hydrated_bloc.dart';
import 'package:injectable_generator/utils.dart';

import 'my_downloads_state.dart';

part 'my_downloads_event.dart';

@singleton
class MyDownloadsBloc extends HydratedBloc<MyDownloadsEvent, MyDownloadsState> {
  MyDownloadsBloc(this._prefsRepository, this._encryptedHlsDownloadService)
    : super(MyDownloadsState()) {
    on<MyDownloadsEvent>((event, emit) {});
    on<SaveCoursesInLocalEvent>(_onSaveCoursesInLocalEvent);
    on<SaveReferenceOfDownloadedFile>(_onSaveReferenceOfDownloadedFile);
    on<DeleteReferenceOfDownloadedFile>(_onDeleteReferenceOfDownloadedFile);
    on<DeleteEveryThingRelatedToCourse>(_onDeleteEveryThingRelatedToCourse);
    on<SaveCourseDetailsInLocalEvent>(_onSaveCourseDetailsInLocalEvent);
    on<SaveLectureDetailsInLocalEvent>(_onSaveLectureDetailsInLocalEvent);
    on<DeleteCoursesWhichAreExpired>(_onDeleteCoursesWhichAreExpired);
    on<SyncDownloadsOwner>(_onSyncDownloadsOwner);
    on<MigrateLectureFileDownloads>(_onMigrateLectureFileDownloads);
    on<RefreshReplacedVideos>(_onRefreshReplacedVideos);

    final userId = _prefsRepository.userId;
    if (!_prefsRepository.isGuest && userId != null && userId.isNotEmpty) {
      add(SyncDownloadsOwner(userId));
    }
    // Expired courses leave the device on every start, not only when the
    // downloads screen is opened.
    add(DeleteCoursesWhichAreExpired());
    add(MigrateLectureFileDownloads());
    add(RefreshReplacedVideos());
  }

  final PrefsRepository _prefsRepository;
  final EncryptedHlsDownloadService _encryptedHlsDownloadService;

  @override
  MyDownloadsState? fromJson(Map<String, dynamic> json) {
    return MyDownloadsState.fromJson(json);
  }

  @override
  Map<String, dynamic>? toJson(MyDownloadsState state) {
    return state.toJson();
  }

  FutureOr<void> _onSaveCoursesInLocalEvent(
    SaveCoursesInLocalEvent event,
    Emitter<MyDownloadsState> emit,
  ) {
    // The server's current subscription dates replace the snapshots saved
    // with the downloads, so a renewal keeps the course on the device.
    _serverCoursesFresh = true;
    final details = Map.of(state.courseIdToCourseDetailsReferences);
    for (final course in event.courses) {
      final saved = details[course.id];
      if (saved == null) continue;
      final expiresAt = DownloadedCourseExpiry.latest(
        saved.subscriptionExpiresAt,
        course.subscriptionExpiresAt,
      );
      if (expiresAt != saved.subscriptionExpiresAt) {
        details[course.id!] = saved.copyWith(subscriptionExpiresAt: expiresAt);
      }
    }
    final previous = {for (final item in state.courses) item.id: item};
    emit(
      state.copyWith(
        courseIdToCourseDetailsReferences: details,
        courses: event.courses.map((item) {
          if (!(item.isFree ?? false)) return item;
          // Keep the first date: a refreshed list must not restart it.
          return item.copyWith(
            freeCourseExpirationAt:
                previous[item.id]?.freeCourseExpirationAt ??
                item.freeCourseExpirationAt ??
                DateTime.now(),
          );
        }).toList(),
      ),
    );
    add(DeleteCoursesWhichAreExpired());
  }

  void _onSaveReferenceOfDownloadedFile(
    SaveReferenceOfDownloadedFile event,
    Emitter<MyDownloadsState> emit,
  ) {
    final nextState = state.withDownloadedFile(
      fileUrl: event.fileUrl,
      localFilePath: event.localFilePath,
      courseId: event.courseId,
      lectureId: event.lectureId,
      courseDetailsModel: event.courseDetailsModel,
      lectureDetailsModel: event.lectureDetailsModel,
    );
    debugPrint(
      '[Downloads] saved reference '
      'courseId=${event.courseId} '
      'lectureId=${event.lectureDetailsModel?.lecture?.id} '
      'courses count=${nextState.courseIdToCourseDetailsReferences.length} '
      'lectures count=${nextState.lectureIdToLectureDetailsReferences.length} '
      'references count=${nextState.urlToFileReferences.length}',
    );
    assert(
      event.courseDetailsModel?.course?.id == event.courseId,
      '[Downloads] course metadata does not match courseId',
    );
    assert(
      event.lectureDetailsModel?.lecture?.id == event.lectureId,
      '[Downloads] lecture metadata does not match lectureId',
    );
    emit(nextState);
  }

  Future<void> _onDeleteEveryThingRelatedToCourse(
    DeleteEveryThingRelatedToCourse event,
    Emitter<MyDownloadsState> emit,
  ) async {
    final lecturesDetails = state.lectureIdToLectureDetailsReferences;
    final filePaths = state.urlToFileReferences;
    final lecturesIds = <String>[];
    final removedFiles = <String>{};
    // Saved metadata can lack ids (older downloads, partial responses):
    // skip those instead of failing the whole removal on a null check.
    for (final lecture
        in state.courseIdToCourseDetailsReferences[event.courseId]?.lectures ??
            const []) {
      final lectureId = lecture.id;
      if (lectureId == null) continue;
      lecturesIds.add(lectureId);
      for (final video in lecturesDetails[lectureId]?.videos ?? const []) {
        final videoKey = video.id;
        if (videoKey == null) continue;
        final url = filePaths[videoKey];
        if (url != null) {
          await _deleteFileFromLocal(path: url, videoId: videoKey);
        }
        removedFiles.add(videoKey);
      }
      for (final item in lecturesDetails[lectureId]?.files ?? const []) {
        final url = filePaths[item.downloadKey];
        if (url != null) {
          await _deleteFileFromLocal(path: url);
        }
        removedFiles.add(item.downloadKey);
      }
      for (final item in lecturesDetails[lectureId]?.questions ?? const []) {
        final url = filePaths[item.imageUrl ?? ''];
        if (url != null) {
          await _deleteFileFromLocal(path: url);
          removedFiles.add(item.imageUrl ?? '');
        }
      }
    }
    // Several courses can be removed at once: apply this removal to the state
    // as it is now, not to the copy taken before the files were deleted, or
    // one removal would bring back the course another one just removed.
    final current = state;
    final nextState = current.copyWith(
      courseIdToCourseDetailsReferences: Map.of(
        current.courseIdToCourseDetailsReferences,
      )..remove(event.courseId),
      urlToFileReferences: Map.of(current.urlToFileReferences)
        ..removeWhere((key, _) => removedFiles.contains(key)),
      lectureIdToLectureDetailsReferences: Map.of(
        current.lectureIdToLectureDetailsReferences,
      )..removeWhere((key, _) => lecturesIds.contains(key)),
      courseIdToFirstDownloadAt: Map.of(current.courseIdToFirstDownloadAt)
        ..remove(event.courseId),
    );
    emit(_pruneEmptyMetadata(nextState));
  }

  void _onSaveCourseDetailsInLocalEvent(
    SaveCourseDetailsInLocalEvent event,
    Emitter<MyDownloadsState> emit,
  ) {
    final String courseId = event.courseDetailsModel.course!.id!;
    // if (!state.courses.any((item) => item.id == courseId)) {
    //   return;
    // }
    Map<String, CourseDetailsModel> coursesDetails = Map.of(
      state.courseIdToCourseDetailsReferences,
    );
    coursesDetails[courseId] = event.courseDetailsModel;
    emit(state.copyWith(courseIdToCourseDetailsReferences: coursesDetails));
  }

  void _onSaveLectureDetailsInLocalEvent(
    SaveLectureDetailsInLocalEvent event,
    Emitter<MyDownloadsState> emit,
  ) {
    final String lectureId = event.lectureDetailsModel.lecture!.id!;
    // if (!state.courses.any((item) => item.id == event.courseId)) {
    //   return;
    // }
    Map<String, LectureDetailsModel> lecturesDetails = Map.of(
      state.lectureIdToLectureDetailsReferences,
    );
    lecturesDetails[lectureId] = event.lectureDetailsModel;
    emit(state.copyWith(lectureIdToLectureDetailsReferences: lecturesDetails));
    // The lecture came from the server: its videos' versions are current.
    final versions = <String, int>{
      for (final video in event.lectureDetailsModel.videos ?? const <Video>[])
        if (video.id != null && video.contentVersion != null)
          video.id!: video.contentVersion!,
    };
    if (versions.isNotEmpty) {
      add(RefreshReplacedVideos(serverVersions: versions));
    }
  }

  Future<void> _deleteFileFromLocal({
    required String path,
    String? videoId,
  }) async {
    try {
      if (path.startsWith('secure-hls://') && videoId != null) {
        await _encryptedHlsDownloadService.deleteVideo(videoId);
      } else {
        await File(path).delete();
      }
    } catch (e) {
      debugPrint(e.toString());
    }
  }

  Future<void> _onDeleteReferenceOfDownloadedFile(
    DeleteReferenceOfDownloadedFile event,
    Emitter<MyDownloadsState> emit,
  ) async {
    Map<String, String> urlToFileReferences = Map.of(state.urlToFileReferences);
    final filePath = urlToFileReferences[event.fileUrl];
    if (filePath != null) {
      try {
        if (filePath.startsWith('secure-hls://')) {
          await _encryptedHlsDownloadService.deleteVideo(event.fileUrl);
        } else {
          await File(filePath).delete();
        }
      } catch (e) {
        debugPrint(e.toString());
      }
    }
    urlToFileReferences.remove(event.fileUrl);
    _prefsRepository.removeQuality(event.fileUrl);
    final nextState = _pruneEmptyMetadata(
      state.copyWith(urlToFileReferences: urlToFileReferences),
    );
    debugPrint(
      '[Downloads] deleted reference=${event.fileUrl} '
      'courses count=${nextState.courseIdToCourseDetailsReferences.length} '
      'lectures count=${nextState.lectureIdToLectureDetailsReferences.length} '
      'references count=${nextState.urlToFileReferences.length}',
    );
    emit(nextState);
  }

  MyDownloadsState _pruneEmptyMetadata(MyDownloadsState source) {
    final lectures = Map<String, LectureDetailsModel>.of(
      source.lectureIdToLectureDetailsReferences,
    );
    final courses = Map<String, CourseDetailsModel>.of(
      source.courseIdToCourseDetailsReferences,
    );
    final references = source.urlToFileReferences;

    bool lectureHasDownloads(LectureDetailsModel lecture) {
      final hasFile =
          lecture.files?.any((file) => references[file.downloadKey] != null) ??
          false;
      final hasVideo =
          lecture.videos?.any(
            (video) => video.id != null && references[video.id] != null,
          ) ??
          false;
      final hasQuestion =
          lecture.questions?.any(
            (question) =>
                question.imageUrl != null &&
                references[question.imageUrl] != null,
          ) ??
          false;
      return hasFile || hasVideo || hasQuestion;
    }

    lectures.removeWhere((_, lecture) => !lectureHasDownloads(lecture));
    courses.removeWhere(
      (_, course) => !(course.lectures ?? []).any(
        (lecture) => lectures.containsKey(lecture.id),
      ),
    );
    return source.copyWith(
      courseIdToCourseDetailsReferences: courses,
      lectureIdToLectureDetailsReferences: lectures,
    );
  }

  /// Downloads belong to one account: the offline license is checked against
  /// the account id and segment keys are stored per account. When another
  /// account signs in on this installation, the previous account's downloads
  /// are unusable and would leak its course list, so they are removed.
  /// Signing back in with the same account keeps them.
  /// Lecture files downloaded by older versions: keyed by their link (the
  /// server stops sending links once files are protected) and stored as plain
  /// PDFs. Each is re-keyed by its id and encrypted in place, once, in the
  /// background on start.
  Future<void> _onMigrateLectureFileDownloads(
    MigrateLectureFileDownloads event,
    Emitter<MyDownloadsState> emit,
  ) async {
    final references = Map<String, String>.of(state.urlToFileReferences);
    var changed = false;
    // An app version from before protected files saved the server's "update
    // the app" page as a file's download (that page was the file's link):
    // drop it, so the real file can be downloaded again.
    for (final entry in references.entries.toList()) {
      if (!isLegacyFileNoticeUrl(entry.key)) continue;
      references.remove(entry.key);
      await _deleteFileFromLocal(path: entry.value, videoId: entry.key);
      changed = true;
    }
    for (final lecture in state.lectureIdToLectureDetailsReferences.values) {
      for (final file in lecture.files ?? const <FileElement>[]) {
        final url = file.fileUrl;
        if (file.id == null || url == null || isLegacyFileNoticeUrl(url)) {
          continue;
        }
        final oldPath = references[url];
        if (oldPath == null || references.containsKey(file.downloadKey)) {
          continue;
        }
        references[file.downloadKey] = oldPath;
        references.remove(url);
        changed = true;
      }
    }
    for (final entry in references.entries.toList()) {
      if (!entry.key.startsWith('file:')) continue;
      final path = entry.value;
      try {
        if (!await File(path).exists() ||
            await SecureFileStore.isEncrypted(path)) {
          continue;
        }
        final encryptedPath = await DownloadingMediaBloc.secureFilePath(
          entry.key.substring('file:'.length),
        );
        await SecureFileStore.instance.encryptExisting(path, encryptedPath);
        references[entry.key] = encryptedPath;
        changed = true;
      } catch (error) {
        debugPrint('[Downloads] could not encrypt an old file: $error');
      }
    }
    if (changed) emit(state.copyWith(urlToFileReferences: references));
  }

  Future<void> _onSyncDownloadsOwner(
    SyncDownloadsOwner event,
    Emitter<MyDownloadsState> emit,
  ) async {
    final owner = state.ownerUserId;
    if (owner == event.userId) return;
    if (owner == null) {
      // State saved before ownership existed: adopt it for the current user.
      emit(state.copyWith(ownerUserId: event.userId));
      return;
    }
    for (final entry in state.urlToFileReferences.entries) {
      await _deleteFileFromLocal(path: entry.value, videoId: entry.key);
    }
    debugPrint('[Downloads] cleared downloads of a previous account');
    emit(MyDownloadsState(ownerUserId: event.userId));
  }

  /// A check of downloaded video versions against the server is running.
  bool _checkingVideoVersions = false;

  /// Overridden in tests.
  @visibleForTesting
  static Future<({Map<String, int> versions, Set<String> deleted})> Function(
    List<String> videoIds,
  )
  fetchVideoVersions = (ids) =>
      GetIt.I<VideoAccessService>().fetchContentVersions(ids);

  /// Overridden in tests: starts downloading a video again.
  @visibleForTesting
  static void Function(DownloadFileEvent event) redownload = (event) =>
      GetIt.I<DownloadingMediaBloc>().add(event);

  /// Overridden in tests: whether this video is being downloaded right now.
  @visibleForTesting
  static bool Function(String videoId) isDownloading = (videoId) =>
      GetIt.I<DownloadingMediaBloc>().state.downloadingStatus[videoId] ??
      false;

  /// Overridden in tests: tells the student a download is being renewed.
  @visibleForTesting
  static void Function(String message) notify = (message) =>
      showMessage(message, hasError: false);

  Future<void> _onRefreshReplacedVideos(
    RefreshReplacedVideos event,
    Emitter<MyDownloadsState> emit,
  ) async {
    if (_prefsRepository.token == null ||
        _prefsRepository.isGuest ||
        _prefsRepository.isTeacher) {
      return;
    }
    final videoIds = [
      for (final entry in state.urlToFileReferences.entries)
        if (entry.value.startsWith('secure-hls://')) entry.key,
    ];
    if (videoIds.isEmpty) return;

    var versions = <String, int>{};
    var deleted = <String>{};
    final known = event.serverVersions;
    if (known != null) {
      for (final id in videoIds) {
        final version = known[id];
        if (version != null) versions[id] = version;
      }
    } else {
      if (_checkingVideoVersions) return;
      _checkingVideoVersions = true;
      try {
        if (await isOffline()) return;
        final result = await fetchVideoVersions(videoIds);
        versions = result.versions;
        deleted = result.deleted.intersection(videoIds.toSet());
      } catch (error) {
        // Offline or an older server without this endpoint: try next time.
        debugPrint('[Downloads] video version check failed: $error');
        return;
      } finally {
        _checkingVideoVersions = false;
      }
    }

    // Downloads whose file the teacher replaced (lower local version).
    final replaced = <String, ({String courseId, String lectureId})>{};
    for (final entry in versions.entries) {
      if (isDownloading(entry.key)) continue;
      try {
        final manifest = await _encryptedHlsDownloadService.loadManifest(
          entry.key,
        );
        if (manifest != null && manifest.contentVersion < entry.value) {
          replaced[entry.key] = (
            courseId: manifest.courseId,
            lectureId: manifest.lectureId,
          );
        }
      } catch (error) {
        debugPrint('[Downloads] unreadable manifest ${entry.key}: $error');
      }
    }
    deleted.removeWhere(isDownloading);
    if (replaced.isEmpty && deleted.isEmpty) return;

    // Taken before the removal: the re-download needs this lecture's and
    // course's saved details, which pruning may drop.
    final before = state;
    final references = Map<String, String>.of(before.urlToFileReferences);
    for (final videoId in {...replaced.keys, ...deleted}) {
      final path = references.remove(videoId);
      if (path != null) {
        await _deleteFileFromLocal(path: path, videoId: videoId);
      }
      debugPrint('[Downloads] removed outdated video $videoId');
    }
    for (final videoId in deleted) {
      _prefsRepository.removeQuality(videoId);
    }
    final current = state;
    emit(
      _pruneEmptyMetadata(
        current.copyWith(
          urlToFileReferences: Map.of(current.urlToFileReferences)
            ..removeWhere(
              (key, _) => replaced.containsKey(key) || deleted.contains(key),
            ),
        ),
      ),
    );

    var restarted = 0;
    for (final entry in replaced.entries) {
      final videoId = entry.key;
      final course =
          before.courseIdToCourseDetailsReferences[entry.value.courseId];
      final lecture =
          before.lectureIdToLectureDetailsReferences[entry.value.lectureId];
      if (course == null || lecture == null) continue;
      final video = lecture.videos?.firstWhereOrNull(
        (item) => item.id == videoId,
      );
      // The new file may not be downloadable any more.
      if (video?.offlineDownloadEnabled == false) continue;
      redownload(
        DownloadFileEvent(
          fileUrl: videoId,
          downloadUrl: videoId,
          quality: _prefsRepository.getQuality(videoId) ?? '720p',
          fileType: 'video',
          fileName: video?.videoName,
          courseId: entry.value.courseId,
          lectureId: entry.value.lectureId,
          courseDetailsModel: course,
          lectureDetailsModel: lecture,
        ),
      );
      restarted++;
    }
    if (restarted > 0) {
      notify(
        restarted == 1
            ? 'غيّر الأستاذ أحد الفيديوهات المحمّلة، يجري تحميل النسخة الجديدة'
            : 'غيّر الأستاذ $restarted من الفيديوهات المحمّلة، يجري تحميل النسخ الجديدة',
      );
    }
  }

  /// Whether this session already received the server's list of active
  /// courses (and so the current subscription dates).
  bool _serverCoursesFresh = false;

  /// Overridden in tests.
  @visibleForTesting
  static Future<bool> Function() isOffline =
      HelperFunctions.lostInternetConnection;

  Future<void> _onDeleteCoursesWhichAreExpired(
    DeleteCoursesWhichAreExpired event,
    Emitter<MyDownloadsState> emit,
  ) async {
    final now = DateTime.now();
    final firstDownloads = Map.of(state.courseIdToFirstDownloadAt);
    final expired = <String>[];
    final awaitingRenewalCheck = <String>[];
    state.courseIdToCourseDetailsReferences.forEach((courseId, course) {
      // Courses downloaded before this date was recorded start their two
      // months now.
      firstDownloads.putIfAbsent(courseId, () => now);
      final active = state.courses.firstWhereOrNull(
        (item) => item.id == courseId,
      );
      if (!DownloadedCourseExpiry.shouldDelete(
        course: course,
        firstDownloadedAt: firstDownloads[courseId],
        renewedSubscriptionExpiresAt: active?.subscriptionExpiresAt,
        now: now,
      )) {
        return;
      }
      if (DownloadedCourseExpiry.endsWithSubscription(course, now)) {
        awaitingRenewalCheck.add(courseId);
      } else {
        expired.add(courseId);
      }
    });
    if (firstDownloads.length != state.courseIdToFirstDownloadAt.length) {
      emit(state.copyWith(courseIdToFirstDownloadAt: firstDownloads));
    }
    // A saved subscription date may be older than a renewal: wait for the
    // server's list, unless there is no connection to get it.
    if (awaitingRenewalCheck.isNotEmpty &&
        (_serverCoursesFresh || await isOffline())) {
      expired.addAll(awaitingRenewalCheck);
    }
    for (final courseId in expired) {
      debugPrint('[Downloads] removing expired course $courseId');
      add(DeleteEveryThingRelatedToCourse(courseId));
    }
  }
}

/// The server's "update the app" page, which app versions from before
/// protected files get as every file's link once files are protected.
bool isLegacyFileNoticeUrl(String url) =>
    url.contains('/files/update-required.pdf');
