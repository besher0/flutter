import 'package:coursaty_student_and_teacher/services/haptics/app_haptics.dart';
import 'package:coursaty_student_and_teacher/app/widgets/adaptive_card_row.dart';
import 'package:coursaty_student_and_teacher/core/platform/lesson_content_policy.dart';
import 'dart:io';

import 'package:coursaty_student_and_teacher/core/common/helper/helper_functions.dart';
import 'package:coursaty_student_and_teacher/core/security/secure_student_content.dart';
import 'package:coursaty_student_and_teacher/core/utils/extensions/build_context.dart';
import 'package:coursaty_student_and_teacher/features/courses/data/model/lecture_details_model.dart';
import 'package:coursaty_student_and_teacher/features/courses/presentation/screens/pdf_viewer_for_decrypted_files_page.dart';
import 'package:coursaty_student_and_teacher/features/courses/presentation/screens/video_details_screen.dart';
import 'package:coursaty_student_and_teacher/features/my_downloads/presentation/bloc/my_downloads_bloc.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_svg/svg.dart';
import 'package:get_it/get_it.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../../../app/widgets/tab_bar_delegate.dart';
import '../../../../app/widgets/title_app_bar.dart';
import '../../../../core/common/constant/design/app_assets.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../courses/presentation/screens/mcq_questions_screen.dart';
import '../../../courses/presentation/widgets/content_item.dart';
import '../../../courses/presentation/widgets/image_header.dart';
import '../bloc/my_downloads_state.dart';
import 'package:coursaty_student_and_teacher/features/study_progress/data/study_progress_store.dart';
import 'package:coursaty_student_and_teacher/features/study_progress/presentation/widgets/studied_toggle.dart';
import '../../../courses/presentation/widgets/course_skeletons.dart';
import 'package:coursaty_student_and_teacher/app/widgets/interaction/app_pressable.dart';

class DownloadedLectureDetails extends StatefulWidget {
  const DownloadedLectureDetails({
    super.key,
    required this.courseId,
    required this.lectureDetailsModel,
  });

  final LectureDetailsModel lectureDetailsModel;
  final String courseId;

  @override
  State<DownloadedLectureDetails> createState() =>
      _DownloadedLectureDetailsState();
}

class _DownloadedLectureDetailsState extends State<DownloadedLectureDetails>
    with SingleTickerProviderStateMixin {
  /// Windows students: the files only (no videos, no quizzes, no tabs).
  final bool _withVideos = LessonContentPolicy.videosAvailable;
  final bool _withQuizzes = LessonContentPolicy.quizzesAvailable;
  late final int _tabCount = 1 + (_withVideos ? 1 : 0) + (_withQuizzes ? 1 : 0);
  late final TabController _tabs = TabController(
    length: _tabCount,
    vsync: this,
    initialIndex: _withVideos ? 1 : 0,
  );
  ScreenCaptureLease? _captureLease;

  @override
  void initState() {
    super.initState();
    _captureLease = StudentContentProtection.claim();
    // A download's copy of the lecture only fills in when the lecture was
    // never opened online (older downloads may list fewer videos).
    final lecture = widget.lectureDetailsModel;
    if (_withVideos && lecture.lecture?.id != null) {
      StudyProgressStore.instance.rememberLectureVideos(lecture.lecture!.id!, [
        for (final video in lecture.videos ?? const <Video>[]) ?video.id,
      ], overwrite: false);
    }
  }

  @override
  void dispose() {
    _captureLease?.release();
    _tabs.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        appBar: TitleAppBar(title: "تفاصيل الدرس"),
        body: SafeArea(
          child: NestedScrollView(
            headerSliverBuilder: (context, innerBoxIsScrolled) {
              return [
                SliverToBoxAdapter(
                  child: Column(
                    children: [
                      Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          ImageHeader(
                            image:
                                widget.lectureDetailsModel.courseImageUrl ?? '',
                          ),
                          15.verticalSpace,
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 16),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  widget.lectureDetailsModel.lecture!.title!,
                                  overflow: TextOverflow.visible,
                                  maxLines: 2,
                                  style: GoogleFonts.cairo(
                                    fontSize: 20,
                                    fontWeight: FontWeight.w700,
                                    color: Theme.of(
                                      context,
                                    ).colorScheme.primary,
                                  ),
                                ),
                                if (_withVideos)
                                  LectureStudyProgress(
                                    lectureId:
                                        widget.lectureDetailsModel.lecture!.id!,
                                  ),
                                if (widget
                                        .lectureDetailsModel
                                        .lecture
                                        ?.description !=
                                    null) ...[
                                  15.verticalSpace,
                                  Row(
                                    children: [
                                      Text(
                                        'عن الدرس',
                                        style: GoogleFonts.cairo(
                                          fontSize: 18,
                                          fontWeight: FontWeight.w700,
                                          color: Theme.of(
                                            context,
                                          ).colorScheme.primary,
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 8),
                                  Text(
                                    widget
                                        .lectureDetailsModel
                                        .lecture!
                                        .description!,
                                    style: GoogleFonts.cairo(
                                      fontSize: 14,
                                      fontWeight: FontWeight.w400,
                                      color: Theme.of(
                                        context,
                                      ).colorScheme.onSurface,
                                      height: 1.8,
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),

                // A single section (files only) needs no tab bar.
                if (_tabCount > 1)
                  SliverPersistentHeader(
                    pinned: true,
                    delegate: TabBarDelegate(
                      TabBar(
                        onTap: (_) => tabTapHaptic(context, controller: _tabs),
                        controller: _tabs,
                        labelColor: AppColors.secondary,
                        unselectedLabelColor: AppColors.greyNormal,
                        indicatorColor: AppColors.secondary,
                        dividerColor: AppColors.secondary.withValues(
                          alpha: 0.1,
                        ),
                        labelStyle: GoogleFonts.cairo(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                        ),
                        tabs: [
                          const Tab(text: 'ملفات'),
                          if (_withVideos) const Tab(text: 'فيديوهات'),
                          if (_withQuizzes) const Tab(text: 'أتمتات'),
                        ],
                      ),
                    ),
                  ),
              ];
            },
            body: FutureBuilder(
              // Copies: filtering the saved lecture's own lists removed the
              // videos that are not downloaded from the downloads state.
              future: _deleteNotDownloadedFilesOnOfflineMode(
                files: List.of(widget.lectureDetailsModel.files ?? []),
                videos: List.of(widget.lectureDetailsModel.videos ?? []),
              ),
              builder: (context, snapShot) {
                if (snapShot.connectionState != ConnectionState.done) {
                  return TabBarView(
                    controller: _tabs,
                    children: [
                      const ContentListSkeleton(),
                      if (_withVideos) const ContentListSkeleton(),
                      if (_withQuizzes) const McqTabSkeleton(),
                    ],
                  );
                }
                final files = snapShot.data['files'];
                final videos = snapShot.data['videos'];
                return TabBarView(
                  controller: _tabs,
                  children: [
                    _FilesTab(courseId: widget.courseId, files: files),
                    if (_withVideos)
                      _VideosTab(
                        courseId: widget.courseId,
                        videos: videos,
                        lectureDetailsModel: widget.lectureDetailsModel,
                      ),
                    if (_withQuizzes)
                      _McqTab(
                        courseId: widget.courseId,
                        questions: widget.lectureDetailsModel.questions ?? [],
                        lectureDetailsModel: widget.lectureDetailsModel,
                      ),
                  ],
                );
              },
            ),
          ),
        ),
      ),
    );
  }

  Future<dynamic>? _deleteNotDownloadedFilesOnOfflineMode({
    required List<FileElement> files,
    required List<Video> videos,
  }) async {
    if (!await HelperFunctions.lostInternetConnection()) {
      return {'files': files, 'videos': videos};
    }
    if (mounted) {
      final savedUrls = context
          .read<MyDownloadsBloc>()
          .state
          .urlToFileReferences;
      files.removeWhere((item) => savedUrls[item.downloadKey] == null);
      videos.removeWhere((item) => savedUrls[item.id!] == null);
      return {'files': files, 'videos': videos};
    }
  }
}

class _FilesTab extends StatelessWidget {
  const _FilesTab({required this.files, required this.courseId});

  final List<FileElement> files;
  final String courseId;

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<MyDownloadsBloc, MyDownloadsState>(
      bloc: GetIt.I<MyDownloadsBloc>(),
      builder: (context, state) {
        List<FileElement> downloaded = List.of(files);
        final existUrls = state.urlToFileReferences;
        downloaded.removeWhere((item) {
          final path = existUrls[item.downloadKey];
          return path == null ||
              path.startsWith('secure-hls://') ||
              !File(path).existsSync();
        });
        return AdaptiveContentList(
          itemCount: downloaded.length,
          physics: NeverScrollableScrollPhysics(),
          itemBuilder: (_, i) {
            final url = downloaded[i].downloadKey;
            final filePath = existUrls[url];
            return ContentItem(
              isExist: true,
              fileUrl: url,
              isVideo: false,
              onTap: () {
                context.pushPage(
                  LectureViewer(
                    lecture: downloaded[i],
                    filePath: filePath!,
                    fromNetwork: false,
                  ),
                );
              },
              actions: [],
              title: downloaded[i].fileName ?? '',
              index: i,
            );
          },
        );
      },
    );
  }
}

class _VideosTab extends StatelessWidget {
  const _VideosTab({
    required this.videos,
    required this.courseId,
    required this.lectureDetailsModel,
  });

  final String courseId;
  final List<Video> videos;
  final LectureDetailsModel lectureDetailsModel;

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<MyDownloadsBloc, MyDownloadsState>(
      bloc: GetIt.I<MyDownloadsBloc>(),
      builder: (context, state) {
        List<Video> downloaded = List.of(videos);
        final existUrls = state.urlToFileReferences;
        downloaded.removeWhere((item) {
          final url = item.id!;
          return existUrls[url] == null;
        });
        return ListView.separated(
          padding: const EdgeInsets.all(16),
          physics: NeverScrollableScrollPhysics(),
          itemCount: downloaded.length,
          separatorBuilder: (_, __) => const SizedBox(height: 10),
          itemBuilder: (_, i) {
            final url = downloaded[i].id!;
            return ContentItem(
              isExist: true,
              fileUrl: url,
              isVideo: true,
              durationSeconds: downloaded[i].durationSeconds,
              onTap: () {
                context.pushPage(
                  VideoDetailsScreen(
                    video: downloaded[i],
                    courseId: courseId,
                    fromNetwork: false,
                    teacher: lectureDetailsModel.teacher,
                  ),
                );
              },
              actions: [VideoStudiedToggle(videoId: url)],
              // ⚠️ Was `videos[i]`: the unfiltered list, so a card showed
              // another video's name when some videos were not downloaded.
              title: downloaded[i].videoName ?? '',
              index: i,
            );
          },
        );
      },
    );
  }
}

class _McqTab extends StatelessWidget {
  const _McqTab({
    required this.questions,
    required this.courseId,
    required this.lectureDetailsModel,
  });

  final String courseId;
  final List<QuestionModel> questions;
  final LectureDetailsModel lectureDetailsModel;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SvgPicture.asset(
            AppAssets.iconQuiz,
            height: 100,
            color: Theme.of(context).colorScheme.primary,
          ),
          Text(
            '${questions.length} سؤال',
            style: GoogleFonts.cairo(
              fontSize: 14,
              fontWeight: FontWeight.w700,
              color: Theme.of(context).colorScheme.primary,
            ),
            textAlign: TextAlign.center,
          ),
          15.verticalSpace,
          AppPressScale(
            child: ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: Theme.of(context).colorScheme.primary,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                padding: const EdgeInsets.symmetric(vertical: 13),
              ),
              onPressed: () {
                AppHaptics.lightTap();
                context.pushPage(
                  McqQuestionsScreen(
                    questions: questions,
                    courseId: courseId,
                    fromNetwork: false,
                    lectureDetailsModelFromDownload: lectureDetailsModel,
                  ),
                );
              },
              child: Text(
                'بدء الأتمتة',
                style: GoogleFonts.cairo(
                  fontWeight: FontWeight.w700,
                  color: Colors.white,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
