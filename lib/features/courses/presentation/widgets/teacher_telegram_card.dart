import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../../app/widgets/interaction/app_pressable.dart';
import '../../../../core/common/constant/design/app_assets.dart';
import '../../../../core/common/helper/helper_functions.dart';
import '../../../../core/common/helper/show_message.dart';
import '../../../../core/utils/telegram_username.dart';

/// «تواصل مع الأستاذ»: the course page's card that opens a Telegram chat
/// with the teacher, shown only when the teacher put their username in
/// their profile. Telegram's blue with a paper plane in the background.
class TeacherTelegramCard extends StatelessWidget {
  const TeacherTelegramCard({
    super.key,
    required this.username,
    this.teacherName,
  });

  /// Without «@».
  final String username;
  final String? teacherName;

  static const _blueTop = Color(0xFF2AABEE);
  static const _blueBottom = Color(0xFF1E88D0);

  Future<void> _open() async {
    try {
      await HelperFunctions.urlLauncher(TelegramUsername.chatUrl(username));
    } catch (_) {
      showMessage('تعذر فتح تلغرام. حاول مجدداً.');
    }
  }

  @override
  Widget build(BuildContext context) {
    final name = teacherName?.trim();
    final radius = BorderRadius.circular(18);
    return Semantics(
      button: true,
      label: 'مراسلة الأستاذ على تلغرام @$username',
      child: AppPressable(
        onTap: _open,
        makeScaleEffectLight: true,
        borderRadius: radius,
        child: Container(
          decoration: BoxDecoration(
            borderRadius: radius,
            gradient: const LinearGradient(
              begin: AlignmentDirectional.topStart,
              end: AlignmentDirectional.bottomEnd,
              colors: [_blueTop, _blueBottom],
            ),
            boxShadow: [
              BoxShadow(
                color: _blueBottom.withValues(alpha: 0.22),
                blurRadius: 14,
                offset: const Offset(0, 6),
              ),
            ],
          ),
          child: ClipRRect(
            borderRadius: radius,
            child: Stack(
              children: [
                // A large faint paper plane in the corner.
                PositionedDirectional(
                  end: -18,
                  bottom: -26,
                  child: Transform.rotate(
                    angle: -0.35,
                    child: Icon(
                      Icons.send_rounded,
                      size: 112,
                      color: Colors.white.withValues(alpha: 0.10),
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(14, 14, 14, 14),
                  child: Row(
                    children: [
                      Container(
                        width: 50,
                        height: 50,
                        padding: const EdgeInsets.all(3),
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: Colors.white,
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withValues(alpha: 0.12),
                              blurRadius: 8,
                              offset: const Offset(0, 3),
                            ),
                          ],
                        ),
                        child: SvgPicture.asset(AppAssets.telegramLogo),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              name == null || name.isEmpty
                                  ? 'تواصل مع الأستاذ'
                                  : 'تواصل مع أ. $name',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: GoogleFonts.cairo(
                                fontSize: 15,
                                fontWeight: FontWeight.w800,
                                color: Colors.white,
                                height: 1.4,
                              ),
                            ),
                            Text(
                              'لديك سؤال؟ راسله على تلغرام',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: GoogleFonts.cairo(
                                fontSize: 12,
                                fontWeight: FontWeight.w500,
                                color: Colors.white.withValues(alpha: 0.88),
                                height: 1.5,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 1,
                              ),
                              decoration: BoxDecoration(
                                color: Colors.white.withValues(alpha: 0.18),
                                borderRadius: BorderRadius.circular(20),
                              ),
                              // The username reads left to right.
                              child: Text(
                                '@$username',
                                textDirection: TextDirection.ltr,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: GoogleFonts.cairo(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w700,
                                  color: Colors.white,
                                  height: 1.5,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 10),
                      // A round white «send» button: the text keeps the
                      // room for the teacher's name.
                      Container(
                        width: 42,
                        height: 42,
                        decoration: BoxDecoration(
                          color: Colors.white,
                          shape: BoxShape.circle,
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withValues(alpha: 0.10),
                              blurRadius: 6,
                              offset: const Offset(0, 2),
                            ),
                          ],
                        ),
                        // Points the way the text reads.
                        child: Transform.flip(
                          flipX:
                              Directionality.of(context) == TextDirection.rtl,
                          child: const Icon(
                            Icons.send_rounded,
                            size: 20,
                            color: _blueBottom,
                          ),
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
