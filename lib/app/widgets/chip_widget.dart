import 'package:flutter/material.dart';
import 'package:flutter_svg/svg.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../core/theme/app_colors.dart';
import 'loading_indicator/inline_loader.dart';

class ChipWidget extends StatelessWidget {
  const ChipWidget({
    this.text,
    required this.iconPath,
    this.iconColor,
    this.isLoading = false,
  });

  final String? text;
  final String iconPath;
  final Color? iconColor;

  /// Shows a small spinner in place of the icon (same size), e.g. while a
  /// like is being sent.
  final bool isLoading;

  @override
  Widget build(BuildContext context) {
    // Dark theme: a soft tint and light text instead of a white chip.
    final scheme = Theme.of(context).colorScheme;
    final dark = Theme.of(context).brightness == Brightness.dark;
    final foreground = dark
        ? scheme.onSurface.withValues(alpha: 0.85)
        : AppColors.primaryDarkActive;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
      decoration: BoxDecoration(
        color: dark
            ? scheme.onSurface.withValues(alpha: 0.08)
            : AppColors.chipBackground,
        borderRadius: BorderRadius.circular(11),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (isLoading)
            InlineLoader(
              size: 12.5,
              strokeWidth: 1.5,
              color: iconColor ?? foreground,
            )
          else
            SvgPicture.asset(
              iconPath,
              height: 12.5,
              color: iconColor ?? foreground,
            ),
          if (text != null) ...{
            const SizedBox(width: 5),
            Flexible(
              child: Text(
                text!,
                overflow: TextOverflow.ellipsis,
                maxLines: 1,
                style: GoogleFonts.cairo(
                  fontSize: 10,
                  fontWeight: FontWeight.w600,
                  color: foreground,
                  height: 1.4,
                ),
              ),
            ),
          },
        ],
      ),
    );
  }
}
