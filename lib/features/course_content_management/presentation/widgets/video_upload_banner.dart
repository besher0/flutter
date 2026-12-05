import 'package:coursaty_student_and_teacher/core/utils/extensions/build_context.dart';
import 'package:coursaty_student_and_teacher/features/course_content_management/presentation/bloc/course_content_management_bloc.dart';
import 'package:coursaty_student_and_teacher/features/course_content_management/presentation/bloc/video_upload_origin.dart';
import 'package:coursaty_student_and_teacher/features/course_content_management/presentation/pages/add_video_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../../core/theme/app_colors.dart';

/// Opens the add/edit video page a running upload belongs to (progress,
/// resume, cancel live there).
Future<void> openVideoUploadPage(
  BuildContext context,
  VideoUploadOrigin origin, {
  bool replace = false,
}) {
  final page = AddVideoScreen(
    lectureId: origin.lectureId,
    courseId: origin.courseId,
    video: origin.video,
    isForEdit: origin.video != null,
    preferredResolution: origin.preferredResolution,
  );
  if (replace) {
    return Navigator.of(
      context,
    ).pushReplacement(MaterialPageRoute<void>(builder: (_) => page));
  }
  return context.pushPage(page);
}

/// While a video uploads (or is paused mid-upload): its name, the progress,
/// and a button back to its page. Nothing otherwise.
///
/// On the teacher's home, course page and lesson pages, so the upload page
/// can be reached from wherever the teacher went after leaving it.
class VideoUploadBanner extends StatelessWidget {
  const VideoUploadBanner({
    super.key,
    this.margin = const EdgeInsets.fromLTRB(16, 12, 16, 0),
  });

  final EdgeInsetsGeometry margin;

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<
      CourseContentManagementBloc,
      CourseContentManagementState
    >(
      buildWhen: (p, c) =>
          p.uploadingProgress != c.uploadingProgress ||
          p.uploadPaused != c.uploadPaused ||
          p.currentlyUploadingFile?.path != c.currentlyUploadingFile?.path,
      builder: (context, state) {
        final bloc = context.read<CourseContentManagementBloc>();
        final path = state.currentlyUploadingFile?.path;
        final params = bloc.upsertVideoParams;
        if (path == null || !state.uploadingProgress.containsKey(path)) {
          return const SizedBox.shrink();
        }
        final origin = bloc.uploadOrigin;
        // A percentage (0–100), as on the upload page; negative while the
        // upload is being prepared.
        final progress = state.uploadingProgress[path] ?? -1;
        final known = progress >= 0;
        final percent = progress.clamp(0.0, 100.0);
        final scheme = Theme.of(context).colorScheme;
        final paused = state.uploadPaused;
        final tint = paused ? AppColors.secondary : scheme.primary;
        return Container(
          margin: margin,
          padding: const EdgeInsetsDirectional.fromSTEB(14, 10, 8, 10),
          decoration: BoxDecoration(
            color: tint.withValues(alpha: 0.10),
            borderRadius: BorderRadius.circular(14),
          ),
          child: Row(
            children: [
              Icon(
                paused
                    ? Icons.pause_circle_rounded
                    : Icons.cloud_upload_rounded,
                color: tint,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // The status, the video's name (it may be Latin, so on
                    // its own) and the percentage at the end: mixed in one
                    // string the text direction scrambled their order.
                    Row(
                      children: [
                        Text(
                          paused
                              ? 'توقف رفع: '
                              : known
                              ? 'جارٍ رفع: '
                              : 'جارٍ تجهيز رفع: ',
                          style: GoogleFonts.cairo(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w700,
                            color: scheme.onSurface,
                          ),
                        ),
                        Flexible(
                          child: Text(
                            params?.videoName ?? 'فيديو',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: GoogleFonts.cairo(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w600,
                              color: scheme.onSurface.withValues(alpha: 0.8),
                            ),
                          ),
                        ),
                        const Spacer(),
                        if (known)
                          Text(
                            '${percent.toStringAsFixed(1)}%',
                            textDirection: TextDirection.ltr,
                            style: GoogleFonts.cairo(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w800,
                              color: tint,
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(4),
                      child: LinearProgressIndicator(
                        minHeight: 5,
                        value: known ? percent / 100 : null,
                        color: tint,
                        backgroundColor: scheme.onSurface.withValues(
                          alpha: 0.08,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 6),
              if (origin != null)
                TextButton(
                  onPressed: () => openVideoUploadPage(context, origin),
                  child: Text(
                    paused ? 'استئناف' : 'عرض التقدم',
                    style: GoogleFonts.cairo(fontWeight: FontWeight.w700),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}

/// On another video's add/edit page while a video uploads: saving or
/// choosing a file waits for that upload (one at a time), and a button opens
/// its page.
class OtherVideoUploadNotice extends StatelessWidget {
  const OtherVideoUploadNotice({super.key, this.videoName, this.onOpen});

  final String? videoName;
  final VoidCallback? onOpen;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final name = videoName?.trim();
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.secondary.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Icon(
                Icons.cloud_upload_rounded,
                color: AppColors.secondary,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  name == null || name.isEmpty
                      ? 'يُرفع الآن فيديو آخر. يمكنك حفظ هذا الفيديو بعد انتهاء رفعه أو إلغائه.'
                      : 'يُرفع الآن فيديو «$name». يمكنك حفظ هذا الفيديو بعد انتهاء رفعه أو إلغائه.',
                  style: GoogleFonts.cairo(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w600,
                    color: scheme.onSurface,
                    height: 1.5,
                  ),
                ),
              ),
            ],
          ),
          if (onOpen != null) ...[
            const SizedBox(height: 8),
            Align(
              alignment: AlignmentDirectional.centerEnd,
              child: FilledButton.icon(
                onPressed: onOpen,
                icon: const Icon(Icons.open_in_new_rounded, size: 18),
                label: Text(
                  'فتح صفحة الرفع',
                  style: GoogleFonts.cairo(fontWeight: FontWeight.w700),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
