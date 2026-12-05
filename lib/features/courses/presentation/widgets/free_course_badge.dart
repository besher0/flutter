import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

/// «مجاني» for a course whose `isFree` is true, shown last among the
/// course's chips (cards and the course page). Same size as `ChipWidget`
/// (padding 8, radius 11, icon 12.5, text 10/w600) so it lines up with its
/// neighbours, but filled: an emerald gradient with a soft top light and a
/// faint glow, so a free course stands out at a glance.
///
/// [large]: the course page's header, where a paid course shows its price.
class FreeCourseChip extends StatelessWidget {
  const FreeCourseChip({super.key, this.large = false});

  final bool large;

  static const _light = Color(0xFF3CCB86);
  static const _deep = Color(0xFF16915A);

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'كورس مجاني',
      child: Container(
        padding: large
            ? const EdgeInsets.symmetric(horizontal: 14, vertical: 6)
            : const EdgeInsets.symmetric(horizontal: 9, vertical: 8),
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            begin: AlignmentDirectional.topStart,
            end: AlignmentDirectional.bottomEnd,
            colors: [_light, _deep],
          ),
          borderRadius: BorderRadius.circular(11),
          boxShadow: [
            BoxShadow(
              color: _deep.withValues(alpha: 0.28),
              blurRadius: 8,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        foregroundDecoration: BoxDecoration(
          borderRadius: BorderRadius.circular(11),
          // A thin light along the top edge: a little depth, like a pill.
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.center,
            colors: [
              Colors.white.withValues(alpha: 0.22),
              Colors.white.withValues(alpha: 0),
            ],
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.card_giftcard_rounded,
              size: large ? 17 : 12.5,
              color: Colors.white,
            ),
            SizedBox(width: large ? 6 : 5),
            Text(
              large ? 'كورس مجاني' : 'مجاني',
              style: GoogleFonts.cairo(
                fontSize: large ? 14 : 10,
                fontWeight: FontWeight.w800,
                color: Colors.white,
                height: 1.4,
                letterSpacing: 0.2,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
