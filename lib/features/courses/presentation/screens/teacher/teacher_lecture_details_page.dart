import 'package:coursaty_student_and_teacher/app/widgets/empty_content_state.dart';
import 'package:coursaty_student_and_teacher/core/common/helper/content_links.dart';
import 'dart:developer';

import 'package:coursaty_student_and_teacher/app/widgets/coursaty_button.dart';
import 'package:coursaty_student_and_teacher/app/widgets/try_again_widget.dart';
import 'package:coursaty_student_and_teacher/app/widgets/video_quality_dialog.dart';
import 'package:coursaty_student_and_teacher/core/common/constant/configuration/url_routes.dart';
import 'package:coursaty_student_and_teacher/core/utils/extensions/build_context.dart';
import 'package:coursaty_student_and_teacher/features/course_content_management/domain/usecases/delete_from_course_usecase.dart';
import 'package:coursaty_student_and_teacher/features/course_content_management/presentation/bloc/course_content_management_bloc.dart';
import 'package:coursaty_student_and_teacher/features/course_content_management/presentation/pages/add_file_screen.dart';
import 'package:coursaty_student_and_teacher/features/course_content_management/presentation/pages/add_video_screen.dart';
import 'package:coursaty_student_and_teacher/features/course_content_management/presentation/pages/upsert_question_page.dart';
import 'package:coursaty_student_and_teacher/features/course_content_management/presentation/widgets/video_upload_banner.dart';
import 'package:coursaty_student_and_teacher/features/courses/data/model/lecture_details_model.dart';
import 'package:coursaty_student_and_teacher/features/courses/presentation/bloc/courses_bloc.dart';
import 'package:coursaty_student_and_teacher/features/courses/presentation/screens/pdf_viewer_for_decrypted_files_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_svg/svg.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../../../../app/widgets/delete_from_download_dialo.dart';
import '../../../../../app/widgets/title_app_bar.dart';
import '../../../../../core/common/constant/design/app_assets.dart';
import '../../../../../core/theme/app_colors.dart';
import '../../widgets/content_item.dart';
import '../mcq_questions_screen.dart';
import '../../widgets/course_skeletons.dart';
import '../../../../../app/widgets/loading_indicator/inline_loader.dart';
import 'package:coursaty_student_and_teacher/app/widgets/interaction/app_pressable.dart';

class TeacherLectureDetailsPage extends StatefulWidget {
  const TeacherLectureDetailsPage({
    super.key,
    required this.courseId,
    required this.lectureId,
    required this.lectureName,
  });

  final String courseId;
  final String lectureId;
  final String lectureName;

  @override
  State<TeacherLectureDetailsPage> createState() =>
      _TeacherLectureDetailsPageState();
}

class _TeacherLectureDetailsPageState extends State<TeacherLectureDetailsPage>
    with SingleTickerProviderStateMixin {
  // Opens on the videos; files and questions are one tab away.
  late final TabController _tabs = TabController(
    length: 3,
    vsync: this,
    initialIndex: 1,
  );

  @override
  void initState() {
    super.initState();
    fetchData();
  }

  void fetchData() {
    BlocProvider.of<CoursesBloc>(context).add(
      GetLectureDetailsEvent(
        lectureId: widget.lectureId,
        courseId: widget.courseId,
      ),
    );
  }

  @override
  void dispose() {
    _tabs.dispose();
    super.dispose();
  }

  /// Free courses open for guests from the copied link (the `fc` flag); known
  /// from the teacher's course page this lesson was opened from.
  bool get _isCourseFree {
    final course = BlocProvider.of<CoursesBloc>(
      context,
    ).state.teacherCourseDetailsResponseModel?.course;
    return course?.id == widget.courseId && (course?.isFree ?? false);
  }

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        appBar: TitleAppBar(
          title: widget.lectureName,
          onCopyLinkTap: () => ContentLinks.copy(
            ContentLinks.lecture(
              lectureId: widget.lectureId,
              lectureName: widget.lectureName,
              courseId: widget.courseId,
              isCourseFree: _isCourseFree,
            ),
          ),
        ),
        body: SafeArea(
          child: Column(
            children: [
              TabBar(
                onTap: (_) => tabTapHaptic(context, controller: _tabs),
                controller: _tabs,
                labelColor: AppColors.secondary,
                unselectedLabelColor: AppColors.greyNormal,
                indicatorColor: AppColors.secondary,
                dividerColor: AppColors.secondary.withValues(alpha: 0.1),
                labelStyle: GoogleFonts.cairo(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                ),
                tabs: const [
                  Tab(text: 'ملفات'),
                  Tab(text: 'فيديوهات'),
                  Tab(text: 'أتمتات'),
                ],
              ),
              BlocConsumer<
                CourseContentManagementBloc,
                CourseContentManagementState
              >(
                listenWhen: (p, c) => p.upsertLecture != c.upsertLecture,
                // Not on every upload progress tick (many per second): the
                // banner below follows the progress on its own.
                buildWhen: (p, c) =>
                    p.upsertLecture != c.upsertLecture ||
                    p.currentlyUploadingFile?.path !=
                        c.currentlyUploadingFile?.path ||
                    p.uploadingProgress.isEmpty !=
                        c.uploadingProgress.isEmpty ||
                    p.uploadPaused != c.uploadPaused,
                listener: (context, state) {
                  if (state.upsertLecture.isSuccess) {
                    BlocProvider.of<CoursesBloc>(context).add(
                      GetLectureDetailsEvent(
                        lectureId: widget.lectureId,
                        courseId: widget.courseId,
                      ),
                    );
                  }
                },
                builder: (context, managementState) {
                  return BlocBuilder<CoursesBloc, CoursesState>(
                    builder: (context, state) {
                      if (state.getLectureDetails.isLoading ||
                          state.getLectureDetails.isInit) {
                        return Expanded(
                          child: TabBarView(
                            controller: _tabs,
                            children: const [
                              ContentListSkeleton(),
                              ContentListSkeleton(),
                              McqTabSkeleton(),
                            ],
                          ),
                        );
                      }
                      if (state.getLectureDetails.isFailed) {
                        return TryAgainWidget(onPress: fetchData);
                      }
                      // While a lecture change is saved the tabs stay on
                      // screen, blocked, with a thin progress bar. A video
                      // upload also reports "saving" until it ends, but it
                      // runs in the background: the page stays usable and a
                      // banner shows its progress.
                      final uploadingVideo = _isUploadingVideo(managementState);
                      return Expanded(
                        child: Column(
                          children: [
                            // Any lesson's upload: its button opens the
                            // page it was started from.
                            if (uploadingVideo) const VideoUploadBanner(),
                            Expanded(
                              child: BusyOverlay(
                                busy:
                                    managementState.upsertLecture.isLoading &&
                                    !uploadingVideo,
                                child: TabBarView(
                                  controller: _tabs,
                                  children: [
                                    _FilesTab(
                                      courseId: widget.courseId,
                                      lectureId: state
                                          .lectureDetailsModel!
                                          .lecture!
                                          .id!,
                                      files:
                                          state.lectureDetailsModel!.files ??
                                          [],
                                    ),
                                    _VideosTab(
                                      courseId: widget.courseId,
                                      lectureId: state
                                          .lectureDetailsModel!
                                          .lecture!
                                          .id!,
                                      videos:
                                          state.lectureDetailsModel!.videos ??
                                          [],
                                    ),
                                    BlocBuilder<CoursesBloc, CoursesState>(
                                      builder: (context, state) {
                                        return _McqTab(
                                          courseId: widget.courseId,
                                          lectureId: state
                                              .lectureDetailsModel!
                                              .lecture!
                                              .id!,
                                          questions:
                                              state
                                                  .lectureDetailsModel
                                                  ?.questions ??
                                              [],
                                        );
                                      },
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ),
                      );
                    },
                  );
                },
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _FilesTab extends StatelessWidget {
  const _FilesTab({
    required this.files,
    required this.courseId,
    required this.lectureId,
  });

  final List<FileElement> files;
  final String courseId;
  final String lectureId;

  @override
  Widget build(BuildContext context) {
    return Stack(
      alignment: Alignment.bottomLeft,
      children: [
        if (files.isEmpty)
          const _EmptyTab(
            kind: EmptyContentKind.files,
            text: 'لا توجد ملفات في هذا الدرس بعد',
          ),
        ListView.separated(
          padding: const EdgeInsets.all(16),
          itemCount: files.length,
          separatorBuilder: (_, __) => const SizedBox(height: 10),
          itemBuilder: (_, i) {
            return ContentItem(
              isVideo: false,
              onTap: () {
                context.pushPage(
                  LectureViewer(
                    lecture: files[i],
                    // Read through an access session (no link needed).
                    filePath: '',
                    fromNetwork: true,
                  ),
                );
              },
              title: files[i].fileName ?? '',
              index: i,
              actions: [],
              onDelete: () {
                _deleteConfirmation(
                  context,
                  false,
                  DeleteFromCourseParams(
                    id: files[i].id!,
                    endpoint: EndPoints.deleteFile(files[i].id!),
                  ),
                  lectureId,
                  courseId,
                );
              },
              onEdit: () {
                context.pushPage(
                  AddFileScreen(
                    lectureId: lectureId,
                    courseId: courseId,
                    fileElement: files[i],
                  ),
                );
              },
            );
          },
        ),
        Padding(
          padding: const EdgeInsets.all(8.0),
          child: FloatingActionButton(
            child: Icon(Icons.add),
            onPressed: () {
              context.pushPage(
                AddFileScreen(lectureId: lectureId, courseId: courseId),
              );
            },
          ),
        ),
      ],
    );
  }
}

Future<void> _deleteConfirmation(
  BuildContext context,
  bool isVideo,
  DeleteFromCourseParams params,
  String lectureId,
  String courseId,
) async {
  await showDialog<void>(
    context: context,
    barrierDismissible: true,
    builder: (_) => DeleteFromDownloadDialo(
      isVideo: isVideo,
      onConfirmed: () {
        context.pop();
        BlocProvider.of<CourseContentManagementBloc>(context).add(
          DeleteFromLectureEvent(
            params: params,
            lectureId: lectureId,
            courseId: courseId,
          ),
        );
      },
    ),
  );
}

class _VideosTab extends StatelessWidget {
  const _VideosTab({
    required this.videos,
    required this.courseId,
    required this.lectureId,
  });

  final String lectureId;
  final String courseId;
  final List<Video> videos;

  @override
  Widget build(BuildContext context) {
    return Stack(
      alignment: Alignment.bottomLeft,
      children: [
        if (videos.isEmpty)
          const _EmptyTab(
            kind: EmptyContentKind.videos,
            text: 'لا توجد فيديوهات في هذا الدرس بعد',
          ),
        ListView.separated(
          padding: const EdgeInsets.all(16),
          itemCount: videos.length,
          separatorBuilder: (_, __) => const SizedBox(height: 10),
          itemBuilder: (_, i) {
            return ContentItem(
              isVideo: true,
              durationSeconds: videos[i].durationSeconds,
              actions: [],
              onEdit: () {
                showVideoQualityDialog(
                  context,
                  toDownload: false,
                  videoId: videos[i].id!,
                  onChooseQuality: (context, quality) {
                    context.pushPage(
                      AddVideoScreen(
                        lectureId: lectureId,
                        courseId: courseId,
                        preferredResolution: quality,
                        video: videos[i],
                        isForEdit: true,
                      ),
                    );
                  },
                );
              },
              onDelete: () {
                _deleteConfirmation(
                  context,
                  false,
                  DeleteFromCourseParams(
                    id: videos[i].id!,
                    endpoint: EndPoints.deleteVideo(videos[i].id!),
                  ),
                  lectureId,
                  courseId,
                );
              },
              onTap: () {
                showVideoQualityDialog(
                  context,
                  toDownload: false,
                  videoId: videos[i].id!,
                  onChooseQuality: (context, quality) {
                    context.pushPage(
                      AddVideoScreen(
                        lectureId: lectureId,
                        courseId: courseId,
                        preferredResolution: quality,
                        video: videos[i],
                        isForEdit: true,
                      ),
                    );
                  },
                );
              },
              title: videos[i].videoName ?? '',
              index: i,
            );
          },
        ),
        Padding(
          padding: const EdgeInsets.all(8.0),
          child: FloatingActionButton(
            child: Icon(Icons.add),
            onPressed: () {
              context.pushPage(
                AddVideoScreen(
                  lectureId: lectureId,
                  courseId: courseId,
                  isForEdit: false,
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}

class _McqTab extends StatelessWidget {
  const _McqTab({
    required this.questions,
    required this.courseId,
    required this.lectureId,
  });

  final String lectureId;
  final String courseId;
  final List<QuestionModel> questions;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(16),
      child: SingleChildScrollView(
        physics: AlwaysScrollableScrollPhysics(),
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
            const SizedBox(height: 12),
            CoursatyPrimaryButton(
              label: "عرض الأسئلة",
              onPressed: () {
                context.pushPage(
                  BlocProvider.value(
                    value: BlocProvider.of<CoursesBloc>(context),
                    child: McqQuestionsScreen(
                      questions: questions,
                      courseId: courseId,
                      onEdit: (QuestionModel q) {
                        context.pushPage(
                          UpsertQuestionPage(
                            lectureId: lectureId,
                            courseId: courseId,
                            question: q,
                          ),
                        );
                      },
                      onDelete: (QuestionModel q) {
                        BlocProvider.of<CourseContentManagementBloc>(
                          context,
                        ).add(
                          DeleteQuestionEvent(
                            params: DeleteFromCourseParams(
                              id: q.id!,
                              endpoint: EndPoints.deleteQuestionEP(id: q.id!),
                            ),
                            lectureId: lectureId,
                            courseId: courseId,
                          ),
                        );
                      },
                    ),
                  ),
                );
              },
            ),
            const SizedBox(height: 12),
            CoursatyPrimaryButton(
              label: "إضافة سؤال جديد",
              onPressed: () {
                context.pushPage(
                  UpsertQuestionPage(lectureId: lectureId, courseId: courseId),
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}

/// A lesson tab with nothing in it yet: says so, and points at the add
/// button.
class _EmptyTab extends StatelessWidget {
  const _EmptyTab({required this.kind, required this.text});

  final EmptyContentKind kind;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Positioned.fill(
      child: EmptyContentState(
        kind: kind,
        title: text,
        message: 'اضغط زر + لإضافة أول عنصر',
      ),
    );
  }
}

/// A video file is being uploaded (or paused mid-upload) in the background.
bool _isUploadingVideo(CourseContentManagementState state) {
  final path = state.currentlyUploadingFile?.path;
  return path != null && state.uploadingProgress.containsKey(path);
}
