import 'dart:async';
import 'dart:developer';
import 'dart:io';

import 'package:coursaty_student_and_teacher/services/crash_reporting.dart';
import 'package:coursaty_student_and_teacher/features/courses/data/model/course_details_model.dart';
import 'package:coursaty_student_and_teacher/features/courses/data/model/lecture_details_model.dart';
import 'package:coursaty_student_and_teacher/core/storage/prefs_repository.dart';
import 'package:coursaty_student_and_teacher/features/my_downloads/data/models/video_security_errors.dart';
import 'package:coursaty_student_and_teacher/features/my_downloads/data/services/encrypted_hls_download_service.dart';
import 'package:coursaty_student_and_teacher/features/my_downloads/data/services/secure_file_store.dart';
import 'package:coursaty_student_and_teacher/features/courses/data/services/file_access_service.dart';
import 'package:coursaty_student_and_teacher/features/my_downloads/presentation/bloc/my_downloads_bloc.dart';
import 'package:coursaty_student_and_teacher/services/background_download_keep_alive.dart';
import 'package:flutter/cupertino.dart';
import 'package:get_it/get_it.dart';
import 'package:injectable/injectable.dart';
import 'package:path_provider/path_provider.dart';
import 'package:bloc/bloc.dart';
import 'package:dio/dio.dart';
import 'package:meta/meta.dart';

import '../../../../../core/common/helper/show_message.dart';

part 'downloading_media_event.dart';

part 'downloading_media_state.dart';

@LazySingleton()
class DownloadingMediaBloc
    extends Bloc<DownloadingMediaEvent, DownloadingMediaState> {
  DownloadingMediaBloc(
    this._prefsRepository,
    this._encryptedHlsDownloadService,
    this._client,
  ) : super(DownloadingMediaState()) {
    _fetchAppDirectory();
    _encryptedHlsDownloadService.cleanupLegacyPlaintextDownloads();
    on<DownloadingMediaEvent>((event, emit) {});
    on<DownloadFileEvent>(_onDownloadFileEvent);
    on<ClearState>(_onClearState);
    on<CancelDownloadEvent>(_onCancelDownloadEvent);
  }

  String _redactLogMessage(String message) {
    return message
        .replaceAll(
          RegExp(r'https?://[^\s]+', caseSensitive: false),
          '<redacted-url>',
        )
        .replaceAll(
          RegExp(
            r'(jwt|token|signature|signedPayload|downloadUrl)[^,\s]*',
            caseSensitive: false,
          ),
          '<redacted-secret>',
        );
  }

  final PrefsRepository _prefsRepository;
  final EncryptedHlsDownloadService _encryptedHlsDownloadService;
  final Dio _client;

  bool appDirFetched = false;
  Directory? appDir;
  final Map<String, CancelToken> _cancelTokens = {};
  final Map<String, String> _currentQualityPerVideo = {};

  static Future<Directory?> get _getAppDirectory async {
    return await getApplicationDocumentsDirectory();
  }

  String _getFileSuffix(String type) {
    switch (type) {
      case "video":
        return ".mp4";
      case "file":
        return ".pdf";
      default:
        return ".png";
    }
  }

  String _getDownloadDirectorySuffix(String type) {
    return "${type}s";
  }

  Future<String> _getPathFromFile({
    required String url,
    required String fileType,
    required String fileName,
  }) async {
    if (!appDirFetched) {
      await _fetchAppDirectory();
    }
    return '${appDir!.path}/${_getDownloadDirectorySuffix(fileType)}/$fileName${_getFileSuffix(fileType)}';
  }

  Future<void> _downloadFileWithResume({
    required String courseId,
    required String url,
    String? originalUrlForVideo,
    String? quality,
    required String filePath,
    required String fileType,
    required CourseDetailsModel? courseDetailsModel,
    required LectureDetailsModel? lectureDetailsModel,
    required Emitter<DownloadingMediaState> emit,
  }) async {
    Map<String, bool> downloadingStatuses;
    final tempPath = '$filePath.temp'; // use temp file for download
    final fileKey = originalUrlForVideo ?? url;
    final tempFile = File(tempPath);
    final existingBytes = tempFile.existsSync() ? tempFile.lengthSync() : 0;
    if (existingBytes == 0) {
      _cancelTokens[filePath] = CancelToken();
    }
    try {
      final response = await _client.get<ResponseBody>(
        url,
        cancelToken: _cancelTokens[filePath],
        options: Options(
          responseType: ResponseType.stream,
          headers: {if (existingBytes > 0) 'Range': 'bytes=$existingBytes-'},
        ),
      );

      final contentLength = response.headers.map['content-length'] != null
          ? int.tryParse(response.headers.map['content-length']!.first) ?? 0
          : 0;

      final totalBytes = existingBytes + contentLength;
      var downloaded = existingBytes;
      final directory = tempFile.parent;

      if (!(await directory.exists())) {
        await directory.create(recursive: true);
      }
      final sink = tempFile.openWrite(mode: FileMode.writeOnlyAppend);
      response.data!.stream.listen(
        (chunk) {
          downloaded += chunk.length;
          sink.add(chunk);
          final progress = (downloaded / totalBytes * 100);
          Map<String, double> downloadingProgress = Map.of(
            state.downloadingProcesses,
          );
          downloadingProgress[fileKey] = progress;
          emit(state.copyWith(downloadingProcesses: downloadingProgress));
        },
        onDone: () async {
          await sink.flush();
          await sink.close();
          if (!(await tempFile.exists())) return;
          final plainBytes = await tempFile.readAsBytes();
          final finalFile = File(filePath);
          await finalFile.writeAsBytes(plainBytes);
          try {
            await tempFile.delete(); // remove temp file
          } catch (e) {
            debugPrint(e.toString());
          }
          downloadingStatuses = Map.of(state.downloadingStatus);
          Map<String, double> downloadingProgress = Map.of(
            state.downloadingProcesses,
          );
          downloadingStatuses.remove(fileKey);
          downloadingProgress.remove(fileKey);
          GetIt.I<MyDownloadsBloc>().add(
            SaveReferenceOfDownloadedFile(
              fileUrl: fileKey,
              localFilePath: filePath,
              courseId: courseId,
              lectureId: lectureDetailsModel?.lecture?.id,
              courseDetailsModel: courseDetailsModel,
              lectureDetailsModel: lectureDetailsModel,
            ),
          );
          if (quality != null) {
            _prefsRepository.setQuality(fileKey, quality);
          }
          emit(
            state.copyWith(
              downloadingStatus: downloadingStatuses,
              downloadingProcesses: downloadingProgress,
              currentDownloadingTasks: state.currentDownloadingTasks - 1,
              currentDownloadingImagesTasks:
                  state.currentDownloadingImagesTasks -
                  (fileType == 'image' ? 1 : 0),
            ),
          );
        },
        cancelOnError: true,
        onError: (e) {
          _handleError(fileKey, fileType, e, emit);
        },
      );
    } catch (e, stackTrace) {
      _handleError(fileKey, fileType, e, emit, stackTrace);
    }
  }

  void _handleError(
    String fileKey,
    String fileType,
    dynamic e,
    Emitter<DownloadingMediaState> emitter, [
    StackTrace? stackTrace,
  ]) {
    Map<String, bool> downloadingStatuses;
    downloadingStatuses = Map.of(state.downloadingStatus);
    Map<String, double> downloadingProgress = Map.of(
      state.downloadingProcesses,
    );
    downloadingStatuses.remove(fileKey);
    downloadingProgress.remove(fileKey);
    emitter(
      state.copyWith(
        downloadingStatus: downloadingStatuses,
        downloadingProcesses: downloadingProgress,
        currentDownloadingTasks: state.currentDownloadingTasks - 1,
        currentDownloadingImagesTasks:
            state.currentDownloadingImagesTasks - (fileType == 'image' ? 1 : 0),
      ),
    );
    final message = e is Error
        ? e.toString().split(': ').skip(1).join(': ')
        : e.toString();
    log(
      'Download failed: type=${e.runtimeType}, message=${_redactLogMessage(message)}',
      stackTrace: stackTrace,
    );
    if (e is DioException && CancelToken.isCancel(e)) {
      return;
    }
    showMessage(
      fileType == 'video'
          ? videoDownloadErrorMessage(e as Object)
          : "حدثت مشكلة أثناء التحميل",
    );
  }

  Future<void> _onDownloadFileEvent(
    DownloadFileEvent event,
    Emitter<DownloadingMediaState> emit,
  ) async {
    if (_prefsRepository.isGuest || _prefsRepository.token == null) {
      showMessage(
        event.fileType == 'video'
            ? 'سجّل الدخول لتحميل الفيديو'
            : 'سجّل الدخول لتحميل الملف',
      );
      return;
    }
    if (event.fileType == 'video' && _prefsRepository.isTeacher) {
      showMessage('تحميل الفيديوهات متاح لحسابات الطلاب فقط');
      return;
    }
    if ((event.fileType == 'video' || event.fileType == 'file') &&
        (event.courseDetailsModel?.course?.id != event.courseId ||
            event.lectureDetailsModel?.lecture?.id != event.lectureId)) {
      debugPrint(
        '[Downloads] blocked download without matching metadata '
        'courseId=${event.courseId} lectureId=${event.lectureId}',
      );
      showMessage('انتظر حتى تكتمل بيانات الدرس ثم أعد المحاولة');
      return;
    }
    final url = event.fileUrl;
    Map<String, bool> downloadingStatuses = Map.of(state.downloadingStatus);
    Map<String, double> downloadingProgress = Map.of(
      state.downloadingProcesses,
    );
    downloadingStatuses[url] = true;
    print('state.currentDownloadingTasks ${state.currentDownloadingTasks}');
    emit(
      state.copyWith(
        downloadingStatus: downloadingStatuses,
        currentDownloadingTasks: state.currentDownloadingTasks + 1,
        currentDownloadingImagesTasks:
            state.currentDownloadingImagesTasks +
            (event.fileType == 'image' ? 1 : 0),
      ),
    );
    if (event.fileType == 'file' && event.file?.id != null) {
      await _downloadSecureFile(event, emit);
      return;
    }
    if (event.fileType == 'video') {
      _cancelTokens[url] = CancelToken();
      await BackgroundDownloadKeepAlive.acquire();
      try {
        await _encryptedHlsDownloadService.download(
          videoId: event.fileUrl,
          courseId: event.courseId,
          lectureId: event.lectureId ?? '',
          preferredResolution: event.quality ?? '720p',
          cancelToken: _cancelTokens[url],
          onProgress: (progress) {
            final downloadingProgress = Map<String, double>.of(
              state.downloadingProcesses,
            );
            downloadingProgress[url] = progress;
            emit(state.copyWith(downloadingProcesses: downloadingProgress));
          },
        );
        downloadingStatuses = Map.of(state.downloadingStatus);
        downloadingProgress = Map.of(state.downloadingProcesses);
        downloadingStatuses.remove(url);
        downloadingProgress.remove(url);
        GetIt.I<MyDownloadsBloc>().add(
          SaveReferenceOfDownloadedFile(
            fileUrl: url,
            localFilePath: 'secure-hls://$url',
            courseId: event.courseId,
            lectureId: event.lectureId,
            courseDetailsModel: event.courseDetailsModel,
            lectureDetailsModel: event.lectureDetailsModel,
          ),
        );
        debugPrint(
          '[Downloads] secure reference queued '
          'courseId=${event.courseId} lectureId=${event.lectureId}',
        );
        if (event.quality != null) {
          _prefsRepository.setQuality(url, event.quality!);
        }
        emit(
          state.copyWith(
            downloadingStatus: downloadingStatuses,
            downloadingProcesses: downloadingProgress,
            currentDownloadingTasks: state.currentDownloadingTasks - 1,
          ),
        );
      } catch (e, stackTrace) {
        _handleError(url, event.fileType, e, emit, stackTrace);
      } finally {
        _cancelTokens.remove(url);
        await BackgroundDownloadKeepAlive.release();
      }
      return;
    }
    String name;
    if (event.fileType == "video") {
      name =
          "${event.fileName ?? url.hashCode}_${event.quality ?? 'default'}_${DateTime.now().toString()}";
    } else {
      name =
          (event.fileName ?? url.split('/').last.split('.').first) +
          DateTime.now().toString();
    }
    String filePath = await _getPathFromFile(
      url: url,
      fileType: event.fileType,
      fileName: name,
    );
    bool exist = await File(filePath).exists();
    if (exist) {
      GetIt.I<MyDownloadsBloc>().add(
        SaveReferenceOfDownloadedFile(
          courseId: event.courseId,
          fileUrl: url,
          localFilePath: filePath,
          lectureId: event.lectureId,
          courseDetailsModel: event.courseDetailsModel,
          lectureDetailsModel: event.lectureDetailsModel,
        ),
      );
      downloadingProgress.remove(url);
      downloadingStatuses.remove(url);
      if (event.quality != null) {
        _prefsRepository.setQuality(url, event.quality!);
      }
      emit(
        state.copyWith(
          downloadingStatus: downloadingStatuses,
          downloadingProcesses: downloadingProgress,
          currentDownloadingTasks: state.currentDownloadingTasks - 1,
          currentDownloadingImagesTasks:
              state.currentDownloadingImagesTasks -
              (event.fileType == 'image' ? 1 : 0),
        ),
      );

      return;
    }
    if (event.fileType == 'video') {
      final previousQuality = _currentQualityPerVideo[url];

      final qualityChanged =
          previousQuality != null && previousQuality != event.quality;

      if (qualityChanged) {
        final oldPath = await _getPathFromFile(
          url: url,
          fileType: event.fileType,
          fileName: "${event.fileName ?? url.hashCode}_$previousQuality",
        );

        final oldTemp = File("$oldPath.temp");

        if (await oldTemp.exists()) {
          await oldTemp.delete();
        }

        final oldFile = File(oldPath);

        if (await oldFile.exists()) {
          await oldFile.delete();
        }
      }
      _currentQualityPerVideo[url] = event.quality!;
    }
    _downloadFileWithResume(
      url: event.downloadUrl,
      originalUrlForVideo: event.fileType == 'video' ? url : null,
      filePath: filePath,
      fileType: event.fileType,
      courseId: event.courseId,
      quality: event.quality,
      courseDetailsModel: event.courseDetailsModel,
      lectureDetailsModel: event.lectureDetailsModel,
      emit: emit,
    );
  }

  /// Where a lecture file is kept, encrypted (app-private folder).
  static Future<String> secureFilePath(String fileId) async {
    final dir = await getApplicationSupportDirectory();
    return '${dir.path}${Platform.pathSeparator}secure_files'
        '${Platform.pathSeparator}$fileId.cfile';
  }

  /// A lecture file: access session, then the bytes streamed and encrypted
  /// chunk by chunk at their position (no plain copy on disk at any time).
  /// An interrupted download resumes from the bytes already stored.
  Future<void> _downloadSecureFile(
    DownloadFileEvent event,
    Emitter<DownloadingMediaState> emit,
  ) async {
    final key = event.fileUrl;
    final file = event.file!;
    final finalPath = await secureFilePath(file.id!);
    final partPath = '$finalPath.part';
    final cancelToken = _cancelTokens[key] = CancelToken();

    void progress(double value) {
      final next = Map<String, double>.of(state.downloadingProcesses);
      next[key] = value;
      emit(state.copyWith(downloadingProcesses: next));
    }

    try {
      final access = await FileAccessService.open(file);
      var writer = await SecureFileStore.instance.openWriter(partPath);
      try {
        var response = await _client.get<ResponseBody>(
          access.url,
          cancelToken: cancelToken,
          options: Options(
            responseType: ResponseType.stream,
            headers: {
              ...access.headers,
              if (writer.writtenBytes > 0)
                'Range': 'bytes=${writer.writtenBytes}-',
            },
          ),
        );
        // The server sent the whole file instead of the rest: start over.
        if (writer.writtenBytes > 0 && response.statusCode != 206) {
          await writer.close();
          await File(partPath).delete();
          writer = await SecureFileStore.instance.openWriter(partPath);
        }
        final length =
            int.tryParse(response.headers.value('content-length') ?? '') ?? 0;
        final total = writer.writtenBytes + length;
        await for (final chunk in response.data!.stream) {
          await writer.add(chunk);
          if (total > 0) progress(writer.writtenBytes / total * 100);
        }
      } finally {
        await writer.close();
      }
      await File(partPath).rename(finalPath);

      GetIt.I<MyDownloadsBloc>().add(
        SaveReferenceOfDownloadedFile(
          fileUrl: key,
          localFilePath: finalPath,
          courseId: event.courseId,
          lectureId: event.lectureId,
          courseDetailsModel: event.courseDetailsModel,
          lectureDetailsModel: event.lectureDetailsModel,
        ),
      );
      final statuses = Map<String, bool>.of(state.downloadingStatus)
        ..remove(key);
      final processes = Map<String, double>.of(state.downloadingProcesses)
        ..remove(key);
      emit(
        state.copyWith(
          downloadingStatus: statuses,
          downloadingProcesses: processes,
          currentDownloadingTasks: state.currentDownloadingTasks - 1,
        ),
      );
    } catch (e, stackTrace) {
      _handleError(key, 'file', e, emit, stackTrace);
    } finally {
      _cancelTokens.remove(key);
    }
  }

  Future<void> _fetchAppDirectory() async {
    if (appDirFetched) return;
    // Get path to save the encrypted file
    appDir = await _getAppDirectory;
    appDirFetched = true;
  }

  FutureOr<void> _onClearState(
    ClearState event,
    Emitter<DownloadingMediaState> emit,
  ) {
    emit(DownloadingMediaState());
  }

  FutureOr<void> _onCancelDownloadEvent(
    CancelDownloadEvent event,
    Emitter<DownloadingMediaState> emit,
  ) async {
    final url = event.fileUrl;
    Map<String, bool> downloadingStatuses = Map.of(state.downloadingStatus);
    Map<String, double> downloadingProgress = Map.of(
      state.downloadingProcesses,
    );
    downloadingStatuses.remove(url);
    downloadingProgress.remove(url);
    if (event.fileType == 'file' && url.startsWith('file:')) {
      // Encrypted lecture file: stop it and drop the partial download.
      _cancelTokens.remove(url)?.cancel();
      try {
        final part = File('${await secureFilePath(url.substring(5))}.part');
        if (await part.exists()) await part.delete();
      } catch (_) {}
      emit(
        state.copyWith(
          downloadingStatus: downloadingStatuses,
          downloadingProcesses: downloadingProgress,
          currentDownloadingTasks: state.currentDownloadingTasks - 1,
        ),
      );
      return;
    }
    String name;
    if (event.fileType == "video") {
      name =
          "${event.fileName ?? event.fileUrl.hashCode}_${_currentQualityPerVideo[event.fileUrl] ?? 'default'}";
    } else {
      name =
          event.fileName ??
          event.fileUrl.split('/').last.split('.').first +
              DateTime.now().toString();
    }
    String filePath = await _getPathFromFile(
      url: event.fileUrl,
      fileType: event.fileType,
      fileName: name,
    );
    (_cancelTokens[filePath] ?? _cancelTokens[url])?.cancel();
    _cancelTokens.remove(filePath);
    _cancelTokens.remove(url);
    // Awaited: a delete that is not awaited throws outside this try (the
    // file usually does not exist yet), which crashed the app on cancel.
    for (final path in ['$filePath.temp', filePath]) {
      try {
        final file = File(path);
        if (await file.exists()) await file.delete();
      } catch (_) {}
    }
    if (event.fileType == 'video') {
      try {
        await _encryptedHlsDownloadService.deleteVideo(event.fileUrl);
      } catch (error, stack) {
        CrashReporting.recordError(error, stack, reason: 'cancel download');
      }
    }

    emit(
      state.copyWith(
        downloadingStatus: downloadingStatuses,
        downloadingProcesses: downloadingProgress,
        currentDownloadingTasks: state.currentDownloadingTasks - 1,
        currentDownloadingImagesTasks:
            state.currentDownloadingImagesTasks -
            (event.fileType == 'image' ? 1 : 0),
      ),
    );
    GetIt.I<MyDownloadsBloc>().add(
      DeleteReferenceOfDownloadedFile(fileUrl: url),
    );
  }
}
