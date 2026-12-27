import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../../app/widgets/interaction/app_pressable.dart';
import '../../../../core/common/constant/design/app_assets.dart';
import '../../../../core/common/helper/helper_functions.dart';
import '../../../../core/common/helper/show_message.dart';
import '../../../../core/utils/telegram_username.dart';

/// The course page's two Telegram buttons on one line, under the chips:
/// «راسل الأستاذ» (Telegram's blue, when the teacher put a username in their
/// profile) and «غروب المناقشة» (Coursaty's teal, when the course has a
/// group). Either may be missing; one alone takes the whole line.
class CourseTelegramButtons extends StatelessWidget {
  const CourseTelegramButtons({super.key, this.teacher, this.group});

  final Widget? teacher;
  final Widget? group;

  @override
  Widget build(BuildContext context) {
    final buttons = [?teacher, ?group];
    if (buttons.isEmpty) return const SizedBox.shrink();
    return Row(
      children: [
        for (var i = 0; i < buttons.length; i++) ...[
          if (i > 0) const SizedBox(width: 10),
          Expanded(child: buttons[i]),
        ],
      ],
    );
  }
}

/// «راسل الأستاذ» with the teacher's «@username»: opens a Telegram chat.
class TeacherTelegramButton extends StatelessWidget {
  const TeacherTelegramButton({super.key, required this.username});

  /// Without «@».
  final String username;

  Future<void> _open() async {
    try {
      await HelperFunctions.urlLauncher(TelegramUsername.chatUrl(username));
    } catch (_) {
      showMessage('تعذر فتح تلغرام. حاول مجدداً.');
    }
  }

  @override
  Widget build(BuildContext context) {
    return TelegramActionButton(
      colors: TelegramActionButton.telegramBlue,
      title: 'راسل الأستاذ',
      subtitle: '@$username',
      subtitleIsLtr: true,
      semanticLabel: 'مراسلة الأستاذ على تلغرام @$username',
      onTap: _open,
    );
  }
}

/// «غروب المناقشة»: open to everyone, or to subscribers only ([locked]
/// when this student can't open it yet; [onTap] then offers to subscribe).
class DiscussionGroupButton extends StatelessWidget {
  const DiscussionGroupButton({
    super.key,
    required this.isPublic,
    required this.locked,
    required this.onTap,
  });

  final bool isPublic;
  final bool locked;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return TelegramActionButton(
      colors: TelegramActionButton.coursatyTeal,
      title: 'غروب المناقشة',
      subtitle: isPublic ? 'متاح للجميع' : 'للمشتركين فقط',
      subtitleIcon: locked ? Icons.lock_rounded : null,
      semanticLabel: isPublic
          ? 'غروب المناقشة مع الأستاذ، متاح للجميع'
          : 'غروب المناقشة مع الأستاذ، للمشتركين فقط',
      onTap: onTap,
    );
  }
}

/// A compact Telegram button: a gradient, the Telegram logo in a white
/// circle, a title and a small line under it, a faint paper plane behind.
class TelegramActionButton extends StatelessWidget {
  const TelegramActionButton({
    super.key,
    required this.colors,
    required this.title,
    required this.subtitle,
    required this.onTap,
    required this.semanticLabel,
    this.subtitleIcon,
    this.subtitleIsLtr = false,
  });

  /// The gradient, from the top start to the bottom end.
  final List<Color> colors;
  final String title;
  final String subtitle;
  final IconData? subtitleIcon;

  /// A «@username» reads left to right.
  final bool subtitleIsLtr;
  final VoidCallback onTap;
  final String semanticLabel;

  static const telegramBlue = [Color(0xFF2AABEE), Color(0xFF1E88D0)];
  static const coursatyTeal = [Color(0xFF2E8A8E), Color(0xFF1F6366)];

  /// The button's height (both buttons of a line are the same).
  static const double height = 60;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(16);
    return Semantics(
      button: true,
      label: semanticLabel,
      excludeSemantics: true,
      child: AppPressable(
        onTap: onTap,
        makeScaleEffectLight: true,
        borderRadius: radius,
        child: Container(
          height: height,
          decoration: BoxDecoration(
            borderRadius: radius,
            gradient: LinearGradient(
              begin: AlignmentDirectional.topStart,
              end: AlignmentDirectional.bottomEnd,
              colors: colors,
            ),
            boxShadow: [
              BoxShadow(
                color: colors.last.withValues(alpha: 0.22),
                blurRadius: 12,
                offset: const Offset(0, 5),
              ),
            ],
          ),
          child: ClipRRect(
            borderRadius: radius,
            child: Stack(
              children: [
                PositionedDirectional(
                  end: -10,
                  bottom: -18,
                  child: Transform.rotate(
                    angle: -0.35,
                    child: Icon(
                      Icons.send_rounded,
                      size: 64,
                      color: Colors.white.withValues(alpha: 0.10),
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsetsDirectional.fromSTEB(10, 8, 10, 8),
                  child: Row(
                    children: [
                      Container(
                        width: 36,
                        height: 36,
                        padding: const EdgeInsets.all(2),
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: Colors.white,
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withValues(alpha: 0.12),
                              blurRadius: 6,
                              offset: const Offset(0, 2),
                            ),
                          ],
                        ),
                        child: SvgPicture.asset(AppAssets.telegramLogo),
                      ),
                      const SizedBox(width: 9),
                      Expanded(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            FittedBox(
                              fit: BoxFit.scaleDown,
                              alignment: AlignmentDirectional.centerStart,
                              child: Text(
                                title,
                                maxLines: 1,
                                style: GoogleFonts.cairo(
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w800,
                                  color: Colors.white,
                                  height: 1.35,
                                ),
                              ),
                            ),
                            Row(
                              children: [
                                if (subtitleIcon != null) ...[
                                  Icon(
                                    subtitleIcon,
                                    size: 11,
                                    color: Colors.white.withValues(alpha: 0.9),
                                  ),
                                  const SizedBox(width: 3),
                                ],
                                Flexible(
                                  child: Text(
                                    subtitle,
                                    textDirection: subtitleIsLtr
                                        ? TextDirection.ltr
                                        : null,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: GoogleFonts.cairo(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w600,
                                      color: Colors.white.withValues(
                                        alpha: 0.9,
                                      ),
                                      height: 1.35,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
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
}
