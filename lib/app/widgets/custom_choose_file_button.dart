import 'dart:io';
import 'package:coursaty_student_and_teacher/app/widgets/preview_file_video.dart';
import 'package:coursaty_student_and_teacher/core/common/helper/helper_functions.dart';
import 'package:coursaty_student_and_teacher/core/theme/app_colors.dart';
import 'package:coursaty_student_and_teacher/features/course_content_management/presentation/bloc/course_content_management_bloc.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../../core/utils/theme_state.dart';
import 'package:image_picker/image_picker.dart';

import 'package:file_picker/file_picker.dart';

import '../../core/platform/app_platform.dart';
import 'file_drop_zone.dart';

class CustomChooseFileButton extends StatefulWidget {
  const CustomChooseFileButton({
    super.key,
    required this.title,
    required this.usedForImage,
    required this.choosedFile,
    this.usedForFile = false,
    this.choosedFileSize,
    this.videoDuration,
  });

  final String title;
  final bool usedForImage;
  final bool usedForFile;
  final ValueNotifier<XFile?> choosedFile;
  final TextEditingController? choosedFileSize;
  final TextEditingController? videoDuration;

  @override
  State<CustomChooseFileButton> createState() => _CustomChooseFileButtonState();
}

class _CustomChooseFileButtonState extends ThemeState<CustomChooseFileButton> {
  final ImagePicker _picker = ImagePicker();

  /// The picker copies the chosen file before returning it, which takes a
  /// while for a large video; the button shows that it is working meanwhile.
  bool _picking = false;

  Future<void> _pickFile() async {
    if (_picking) return;
    setState(() => _picking = true);
    try {
      await _pickFileNow();
    } on PlatformException catch (error) {
      // already_active: the picker still holds an earlier request.
      debugPrint('file picker: ${error.code}');
    } finally {
      if (mounted) setState(() => _picking = false);
    }
  }

  Future<void> _pickFileNow() async {
    widget.choosedFile.value = null;

    final XFile? file;
    if (widget.usedForFile) {
      List<PlatformFile>? result = await FilePicker.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['pdf'],
      );
      if (result.isNotEmpty) {
        file = XFile(result.single.path!);
      } else {
        file = null;
      }
    } else if (!widget.usedForImage && AppPlatform.isDesktop) {
      file = await _pickDesktopVideo();
    } else {
      file = await (widget.usedForImage
          ? _picker.pickImage(source: ImageSource.gallery)
          : _picker.pickVideo(source: ImageSource.gallery));
    }
    widget.choosedFile.value = file;
  }

  /// Windows: the video dialog runs on its own thread (file_picker), never on
  /// the app's main thread.
  ///
  /// ⚠️ image_picker ran it on the main thread, which media_kit also blocks
  /// while it creates or frees a video picture (the chosen video's preview,
  /// the edited video's player). Choosing another video with the button then
  /// sometimes froze the page for good («not responding»); dropping a file
  /// (no dialog) never did. The new file is applied a moment after the
  /// dialog closes, so the old preview is not freed while Windows gives the
  /// window back its focus.
  Future<XFile?> _pickDesktopVideo() async {
    final result = await FilePicker.pickFiles(type: FileType.video);
    final path = result.isEmpty ? null : result.single.path;
    if (path == null) return null;
    await Future<void>.delayed(const Duration(milliseconds: 300));
    return XFile(path);
  }

  /// Desktop: videos and PDF files can also be dragged from the explorer
  /// ([FileDropZone]); images keep the plain button.
  bool get _useDropZone => AppPlatform.isDesktop && !widget.usedForImage;

  Widget _dropZone(BuildContext context) {
    final kind = widget.usedForFile ? DropFileKind.pdf : DropFileKind.video;
    if (kind == DropFileKind.pdf) {
      return ValueListenableBuilder<XFile?>(
        valueListenable: widget.choosedFile,
        builder: (context, file, _) => FileDropZone(
          kind: kind,
          file: file,
          picking: _picking,
          onPick: _pickFile,
          onFile: (dropped) => widget.choosedFile.value = dropped,
          onClear: () => widget.choosedFile.value = null,
        ),
      );
    }
    // The chosen video lives in the bloc (it survives leaving the page while
    // it uploads); choosing one goes through [choosedFile] as before.
    return BlocBuilder<
      CourseContentManagementBloc,
      CourseContentManagementState
    >(
      buildWhen: (p, c) =>
          p.currentlyUploadingFile?.path != c.currentlyUploadingFile?.path ||
          p.uploadingProgress != c.uploadingProgress,
      builder: (context, state) {
        final file = state.currentlyUploadingFile;
        final uploading =
            file != null && state.uploadingProgress.containsKey(file.path);
        return FileDropZone(
          kind: kind,
          file: file,
          picking: _picking,
          lockedReason: uploading
              ? 'جارٍ رفع هذا الفيديو، ألغِ الرفع أولاً لتغييره'
              : null,
          onPick: _pickFile,
          onFile: (dropped) => widget.choosedFile.value = dropped,
          onClear: () {
            widget.choosedFile.value = null;
            context.read<CourseContentManagementBloc>().add(
              VideoSelectedEvent(file: null),
            );
          },
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          widget.title,
          style: GoogleFonts.cairo(color: colorScheme.primary, fontSize: 16),
        ),
        10.verticalSpace,
        Column(
          children: [
            if (_useDropZone)
              // The whole form's width (the column would size it to its
              // content).
              SizedBox(width: double.infinity, child: _dropZone(context))
            else
              InkWell(
                onTap: _pickFile,
                child: Container(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(6),
                    border: Border.all(color: colorScheme.outline),
                  ),
                  child: Row(
                    children: [
                      Container(
                        padding: EdgeInsets.all(5),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.only(
                            topRight: Radius.circular(6),
                            bottomRight: Radius.circular(6),
                          ),
                          color: colorScheme.primary.withValues(alpha: 0.10),
                        ),
                        child: Text(
                          "رفع ${widget.usedForFile
                              ? "ملف"
                              : widget.usedForImage
                              ? "صورة"
                              : "فيديو"}",
                          style: GoogleFonts.cairo(fontSize: 14),
                        ),
                      ),
                      // Takes the rest of the row (was `1.sw - 150`, which on a
                      // desktop window is wider than the form and overflowed).
                      Expanded(
                        child: ValueListenableBuilder<XFile?>(
                          valueListenable: widget.choosedFile,
                          builder: (context, file, _) {
                            if (_picking) {
                              return Container(
                                padding: EdgeInsets.all(5),
                                child: Row(
                                  children: [
                                    const SizedBox(
                                      width: 16,
                                      height: 16,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                      ),
                                    ),
                                    8.horizontalSpace,
                                    Flexible(
                                      child: Text(
                                        widget.usedForImage ||
                                                widget.usedForFile
                                            ? "جارٍ تجهيز الملف…"
                                            : "جارٍ تجهيز الفيديو من الذاكرة…",
                                        overflow: TextOverflow.ellipsis,
                                        style: GoogleFonts.cairo(fontSize: 14),
                                      ),
                                    ),
                                  ],
                                ),
                              );
                            }
                            return Container(
                              padding: EdgeInsets.all(5),
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.only(
                                  topLeft: Radius.circular(6),
                                  bottomLeft: Radius.circular(6),
                                ),
                              ),
                              child: Text(
                                file == null ? "إضافة ملف" : file.name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: GoogleFonts.cairo(
                                  fontWeight: FontWeight.w400,
                                  fontSize: 16,
                                ),
                              ),
                            );
                          },
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            10.verticalSpace,
            ValueListenableBuilder(
              valueListenable: widget.choosedFile,
              builder: (context, file, _) {
                return Column(
                  children: [
                    file == null || widget.usedForFile
                        ? SizedBox.shrink()
                        : widget.usedForImage
                        ? Image.file(
                            File(file.path),
                            height: 150,
                            width: double.infinity,
                          )
                        : SizedBox.shrink(),
                    widget.choosedFileSize != null &&
                            widget.usedForFile &&
                            file != null
                        ? FutureBuilder(
                            future: getReadableFileSize(file.path),
                            builder: (context, snapshot) {
                              if (snapshot.connectionState ==
                                  ConnectionState.done) {
                                return snapshot.data == null || _useDropZone
                                    ? SizedBox.shrink()
                                    : Text("حجم الملف: ${snapshot.data!}");
                              }
                              return SizedBox.shrink();
                            },
                          )
                        : SizedBox.shrink(),
                  ],
                );
              },
            ),
            if (!widget.usedForImage && !widget.usedForFile)
              BlocBuilder<
                CourseContentManagementBloc,
                CourseContentManagementState
              >(
                buildWhen: (p, c) =>
                    p.currentlyUploadingFile.hashCode !=
                    c.currentlyUploadingFile.hashCode,
                builder: (context, state) {
                  return state.currentlyUploadingFile == null
                      ? SizedBox.shrink()
                      : Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            10.verticalSpace,
                            PreviewFileVideo(
                              key: ValueKey(state.currentlyUploadingFile!.path),
                              filePath: state.currentlyUploadingFile!.path,
                              videoDuration: widget.videoDuration!,
                            ),
                            FutureBuilder(
                              future: getReadableFileSize(
                                state.currentlyUploadingFile!.path,
                              ),
                              builder: (context, snapshot) {
                                if (snapshot.connectionState ==
                                    ConnectionState.done) {
                                  return snapshot.data == null || _useDropZone
                                      ? SizedBox.shrink()
                                      : Text("حجم الملف: ${snapshot.data!}");
                                }
                                return SizedBox.shrink();
                              },
                            ),
                          ],
                        );
                },
              ),
          ],
        ),
        15.verticalSpace,
      ],
    );
  }

  Future<String?> getReadableFileSize(String filePath) async {
    final file = File(filePath);

    if (!await file.exists()) {
      widget.choosedFileSize?.text = '';
      return null;
    }

    final bytes = await file.length();

    final result = HelperFunctions.getSizeFromBytes(bytes);
    widget.choosedFileSize?.text = result;
    return result;
  }
}
