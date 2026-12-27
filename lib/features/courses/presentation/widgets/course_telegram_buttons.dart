import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../../app/widgets/interaction/app_pressable.dart';
import '../../../../core/common/helper/helper_functions.dart';
import '../../../../core/common/helper/show_message.dart';
import '../../../../core/utils/telegram_username.dart';

/// The course page's two Telegram buttons on one line, under the chips, in
/// the app's colours: «راسل الأستاذ» filled with the primary teal (when the
/// teacher put a username in their profile) and «غروب المناقشة» in a light
/// tint of it (when the course has a group). Either may be missing; one alone
/// takes the whole line.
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
      filled: false,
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

/// A compact Telegram button in the app's colours: [filled] with the primary
/// colour (white text, white Telegram mark) or a light tint of it (primary
/// text and border, primary Telegram mark); a title, a small line under it and
/// a faint paper plane behind.
class TelegramActionButton extends StatelessWidget {
  const TelegramActionButton({
    super.key,
    required this.title,
    required this.subtitle,
    required this.onTap,
    required this.semanticLabel,
    this.filled = true,
    this.subtitleIcon,
    this.subtitleIsLtr = false,
  });

  final String title;
  final String subtitle;
  final IconData? subtitleIcon;
  final bool filled;

  /// A «@username» reads left to right.
  final bool subtitleIsLtr;
  final VoidCallback onTap;
  final String semanticLabel;

  /// The button's height (both buttons of a line are the same).
  static const double height = 60;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final dark = Theme.of(context).brightness == Brightness.dark;
    final primary = scheme.primary;
    final radius = BorderRadius.circular(16);

    final foreground = filled ? scheme.onPrimary : primary;
    final subtitleColor = filled
        ? scheme.onPrimary.withValues(alpha: 0.85)
        : scheme.onSurface.withValues(alpha: 0.65);
    final decoration = filled
        ? BoxDecoration(
            borderRadius: radius,
            gradient: LinearGradient(
              begin: AlignmentDirectional.topStart,
              end: AlignmentDirectional.bottomEnd,
              colors: [Color.lerp(primary, Colors.white, 0.14)!, primary],
            ),
            boxShadow: [
              BoxShadow(
                color: primary.withValues(alpha: 0.25),
                blurRadius: 12,
                offset: const Offset(0, 5),
              ),
            ],
          )
        : BoxDecoration(
            borderRadius: radius,
            color: primary.withValues(alpha: dark ? 0.16 : 0.07),
            border: Border.all(color: primary.withValues(alpha: 0.35)),
          );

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
          decoration: decoration,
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
                      color: foreground.withValues(alpha: filled ? 0.10 : 0.07),
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsetsDirectional.fromSTEB(10, 8, 10, 8),
                  child: Row(
                    children: [
                      TelegramMark(
                        size: 36,
                        circle: filled ? scheme.onPrimary : primary,
                        plane: filled ? primary : scheme.onPrimary,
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
                                  color: foreground,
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
                                    color: subtitleColor,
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
                                      color: subtitleColor,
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

/// Telegram's mark (a paper plane in a circle) in any two colours, so it can
/// follow the app's palette instead of Telegram's blue.
class TelegramMark extends StatelessWidget {
  const TelegramMark({
    super.key,
    required this.circle,
    required this.plane,
    this.size = 36,
  });

  final Color circle;
  final Color plane;
  final double size;

  static String _hex(Color color) =>
      '#${(color.toARGB32() & 0xFFFFFF).toRadixString(16).padLeft(6, '0')}';

  static const _planePath =
      'M54.3 118.8c35-15.2 58.3-25.3 70-30.2 33.3-13.9 40.3-16.3 44.8-16.4 1 0 '
      '3.2.2 4.7 1.4 1.2 1 1.5 2.3 1.7 3.3.2 1 .4 3.1.2 4.7-1.8 19-9.6 '
      '65.1-13.6 86.3-1.7 9-5 12-8.2 12.3-7 .6-12.3-4.6-19-9-10.6-6.9-16.5-'
      '11.2-26.8-18-11.9-7.8-4.2-12.1 2.6-19.1 1.8-1.8 32.5-29.8 33.1-32.3.1-'
      '.3.1-1.5-.6-2.1-.7-.6-1.7-.4-2.5-.2-1.1.2-17.9 11.4-50.6 33.5-4.8 3.3-'
      '9.1 4.9-13 4.8-4.3-.1-12.5-2.4-18.7-4.4-7.5-2.4-13.5-3.7-13-7.9.3-2.2 '
      '3.3-4.4 8.9-6.7z';

  @override
  Widget build(BuildContext context) {
    final svg =
        '<svg width="240" height="240" viewBox="0 0 240 240" '
        'xmlns="http://www.w3.org/2000/svg">'
        '<circle cx="120" cy="120" r="120" fill="${_hex(circle)}" '
        'fill-opacity="${circle.a.toStringAsFixed(3)}"/>'
        '<path fill="${_hex(plane)}" '
        'fill-opacity="${plane.a.toStringAsFixed(3)}" d="$_planePath"/>'
        '</svg>';
    return SvgPicture.string(svg, width: size, height: size);
  }
}
