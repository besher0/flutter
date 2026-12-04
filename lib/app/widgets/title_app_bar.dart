import 'package:coursaty_student_and_teacher/core/utils/responsive_padding.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:get_it/get_it.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../core/common/constant/design/app_assets.dart';
import '../../core/platform/app_layout.dart';
import '../../core/storage/prefs_repository.dart';
import '../../core/theme/app_colors.dart';
import '../../features/auth/presentation/bloc/auth_bloc.dart';

class TitleAppBar extends StatelessWidget implements PreferredSizeWidget {
  const TitleAppBar({
    super.key,
    required this.title,
    this.onBellTap,
    this.onBackTap,
    this.onShareTap,
    this.onCopyLinkTap,
    this.action,
    this.displayName = false,
  });

  final String title;
  final VoidCallback? onShareTap;

  /// Teachers copy the page's link (students share it with [onShareTap]).
  final VoidCallback? onCopyLinkTap;
  final VoidCallback? onBellTap;
  final VoidCallback? onBackTap;
  final Widget? action;
  final bool displayName;

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<AuthBloc, AuthState>(
      buildWhen: (p, c) => p.updateProfileStatus != c.updateProfileStatus,
      builder: (context, state) {
        // A section of the desktop shell: nothing to go back to.
        final embedded = EmbeddedInDesktopShell.of(context);
        // Desktop: titles are large and at the start, like the sections'
        // headers (pushed pages keep their back arrow).
        final desktopStyle = embedded || AppLayout.hasSidebar(context);
        return AppBar(
          automaticallyImplyLeading: !embedded,
          leadingWidth: 40.w,
          foregroundColor: Theme.of(context).colorScheme.primary,
          actionsPadding: HWEdgeInsetsDirectional.only(end: 10),
          actions: [
            // In the desktop shell the notifications are in the sidebar.
            if (onBellTap != null && !embedded)
              InkWell(
                onTap: onBellTap,
                child: SvgPicture.asset(
                  AppAssets.iconBell,
                  height: 24,
                  color: Theme.of(context).colorScheme.primary,
                ),
              ),
            if (onShareTap != null)
              InkWell(
                onTap: onShareTap,
                child: SvgPicture.asset(
                  AppAssets.iconShare,
                  height: 24,
                  color: Theme.of(context).colorScheme.primary,
                ),
              ),
            if (onCopyLinkTap != null)
              Tooltip(
                message: 'نسخ الرابط',
                child: InkWell(
                  onTap: onCopyLinkTap,
                  child: Icon(
                    Icons.copy_rounded,
                    size: 24,
                    color: Theme.of(context).colorScheme.primary,
                  ),
                ),
              ),
            action ?? SizedBox.shrink(),
          ],
          leading: onBackTap == null || embedded
              ? null
              : Padding(
                  padding: HWEdgeInsetsDirectional.only(start: 10),
                  child: InkWell(
                    onTap: onBackTap ?? () => Navigator.of(context).pop(),
                    child: Icon(
                      Icons.arrow_back_outlined,
                      size: 30,
                      color: Theme.of(context).colorScheme.primary,
                    ),
                  ),
                ),
          // In the desktop shell the title reads like the other sections'
          // headers: large, at the start, lined up with the content.
          titleSpacing: desktopStyle ? (embedded ? 20 : 4) : null,
          title: Text(
            displayName ? 'مرحبا ${GetIt.I<PrefsRepository>().name}' : title,
            style: desktopStyle
                ? GoogleFonts.cairo(
                    fontSize: 24,
                    fontWeight: FontWeight.w800,
                    color: Theme.of(context).colorScheme.onSurface,
                    height: 1.3,
                  )
                : GoogleFonts.cairo(
                    fontSize: 18,
                    fontWeight: FontWeight.w500,
                    color: Theme.of(context).colorScheme.primary,
                    height: 1.4,
                  ),
          ),
          centerTitle: !desktopStyle,
        );
      },
    );
  }

  @override
  Size get preferredSize => Size.fromHeight(kToolbarHeight);
}
