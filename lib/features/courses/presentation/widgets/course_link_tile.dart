import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:google_fonts/google_fonts.dart';

/// A plain link on the course page: the app's icon and its name, no button
/// background (Telegram channel, Instagram page, the teacher's group).
class CourseLinkTile extends StatelessWidget {
  const CourseLinkTile({
    super.key,
    required this.title,
    required this.assetUrl,
    required this.onTap,
    this.isSvg = false,
    this.subtitle,
  });

  final String title;

  /// A small line under the title («للمشتركين فقط»).
  final String? subtitle;
  final String assetUrl;
  final VoidCallback onTap;
  final bool isSvg;

  static const double _iconSize = 28;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 2),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox.square(
              dimension: _iconSize,
              child: isSvg
                  ? SvgPicture.asset(assetUrl)
                  : Image.asset(assetUrl, fit: BoxFit.contain),
            ),
            const SizedBox(width: 10),
            Flexible(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    title,
                    style: GoogleFonts.cairo(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                      color: Theme.of(context).colorScheme.onSurface,
                    ),
                  ),
                  if (subtitle != null)
                    Text(
                      subtitle!,
                      style: GoogleFonts.cairo(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w600,
                        height: 1.3,
                        color: Theme.of(
                          context,
                        ).colorScheme.onSurface.withValues(alpha: 0.6),
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
