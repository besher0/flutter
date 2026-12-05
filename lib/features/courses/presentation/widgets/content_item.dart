import 'package:coursaty_student_and_teacher/app/widgets/tint_chip.dart';
import 'package:coursaty_student_and_teacher/core/platform/app_layout.dart';
import 'package:coursaty_student_and_teacher/services/haptics/app_haptics.dart';
import 'package:coursaty_student_and_teacher/app/widgets/interaction/app_pressable.dart';
import 'package:coursaty_student_and_teacher/app/widgets/delete_from_download_dialo.dart';
import 'package:coursaty_student_and_teacher/core/storage/prefs_repository.dart';
import 'package:coursaty_student_and_teacher/core/utils/extensions/build_context.dart';
import 'package:coursaty_student_and_teacher/features/my_downloads/presentation/bloc/my_downloads_bloc.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:get_it/get_it.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/utils/responsive_padding.dart';

class ContentItem extends StatelessWidget {
  const ContentItem({
    super.key,
    required this.index,
    required this.onTap,
    this.iconPath,
    required this.title,
    required this.actions,
    this.itemColor,
    this.onEdit,
    this.onDelete,
    this.size,
    this.fileUrl,
    this.isExist = false,
    required this.isVideo,
    this.durationSeconds,
  });

  /// A video's length, shown under its title in the lessons' chip style.
  final int? durationSeconds;

  final Color? itemColor;
  final String? iconPath;
  final int index;
  final void Function() onTap;
  final String title;
  final List<Widget> actions;
  final Function()? onEdit, onDelete;
  final String? size;
  final bool isExist;
  final String? fileUrl;
  final bool isVideo;

  @override
  Widget build(BuildContext context) {
    final quality = GetIt.I<PrefsRepository>().getQuality(fileUrl ?? '');
    // Desktop: a taller card, a larger name and number, and more room
    // between the action icons (they sat 5 px apart for a mouse).
    final wide = AppLayout.isWide(context);
    final actionGap = wide ? 14.0 : 5.0;
    // The whole card is the button (opens the video or file): it shrinks
    // under the finger and gives a light tap. The buttons inside (studied,
    // download, delete) keep their own taps.
    return AppPressScale(
      scale: PressScale.card,
      child: InkWell(
        onTap: () {
          AppHaptics.lightTap();
          onTap();
        },
        splashColor: Colors.transparent,
        highlightColor: Colors.transparent,
        child: Container(
          decoration: BoxDecoration(
            color: Theme.of(context).colorScheme.surface,
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.08),
                spreadRadius: 0,
                blurRadius: 10.22,
                offset: Offset(0, 2.5),
              ),
            ],
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: Theme.of(context).colorScheme.outline),
          ),
          child: IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Container(
                  constraints: BoxConstraints(minHeight: wide ? 104 : 80),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadiusDirectional.only(
                      topStart: Radius.circular(12),
                      bottomStart: Radius.circular(12),
                    ),
                    color:
                        itemColor ??
                        [
                          Theme.of(context).colorScheme.primary,
                          AppColors.secondary,
                        ][index % 2],
                  ),
                  child: Center(
                    child: Padding(
                      padding: wide
                          ? const EdgeInsets.symmetric(horizontal: 18)
                          : HWEdgeInsets.symmetric(horizontal: 12.0),
                      child: iconPath != null
                          ? SvgPicture.asset(
                              iconPath!,
                              color: Theme.of(context).colorScheme.onPrimary,
                              height: wide ? 20 : 15,
                            )
                          : Text(
                              '${index + 1}',
                              style: GoogleFonts.cairo(
                                fontWeight: FontWeight.w800,
                                color: Theme.of(context).colorScheme.onPrimary,
                                fontSize: wide ? 22 : 16,
                              ),
                            ),
                    ),
                  ),
                ),
                SizedBox(width: wide ? 16 : 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: GoogleFonts.cairo(
                          fontSize: wide ? 19 : 16,
                          fontWeight: FontWeight.bold,
                          color:
                              itemColor ??
                              Theme.of(context).colorScheme.onSurface,
                        ),
                      ),
                      if (isVideo)
                        StudyStatsChips(durationSeconds: durationSeconds),
                    ],
                  ),
                ),
                Padding(
                  padding: EdgeInsets.only(left: wide ? 18 : 10.w),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          for (int i = 0; i < actions.length; i++) ...[
                            actions[i],
                            // Desktop: also between the last action and
                            // edit/delete (they touched each other).
                            if (i != actions.length - 1 ||
                                (wide &&
                                    (onEdit != null ||
                                        onDelete != null ||
                                        isExist))) ...[
                              SizedBox(width: actionGap),
                              SizedBox(
                                height: 30,
                                child: VerticalDivider(
                                  color: AppColors.greyLight,
                                  width: 1,
                                ),
                              ),
                              SizedBox(width: actionGap),
                            ],
                          ],
                          if (onEdit != null) ...{
                            InkWell(
                              onTap: onEdit,
                              child: Icon(Icons.edit, size: wide ? 26 : 24),
                            ),
                            SizedBox(width: wide ? 16 : 10),
                          },
                          if (onDelete != null || isExist) ...{
                            Tooltip(
                              message: 'حذف',
                              child: InkWell(
                                onTap:
                                    onDelete ??
                                    () {
                                      _deleteConfirmation(context);
                                    },
                                child: Icon(
                                  Icons.delete,
                                  color: Colors.red,
                                  size: wide ? 26 : 24,
                                ),
                              ),
                            ),
                            SizedBox(width: wide ? 16 : 10),
                          },
                        ],
                      ),
                      // The quality the video was downloaded in, under the
                      // actions (studied / delete).
                      if (isVideo && isExist && quality != null) ...[
                        Text(
                          "الدقة: $quality",
                          style: GoogleFonts.cairo(
                            fontWeight: FontWeight.w700,
                            color: Theme.of(context).colorScheme.primary,
                            fontSize: 12,
                            height: 1.4,
                          ),
                        ),
                        10.verticalSpace,
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _deleteConfirmation(BuildContext context) async {
    await showDialog<void>(
      context: context,
      barrierDismissible: true,
      builder: (_) => DeleteFromDownloadDialo(
        isVideo: isVideo,
        onConfirmed: () {
          context.pop();
          if (fileUrl != null) {
            GetIt.I<MyDownloadsBloc>().add(
              DeleteReferenceOfDownloadedFile(fileUrl: fileUrl!),
            );
          }
        },
      ),
    );
  }
}
