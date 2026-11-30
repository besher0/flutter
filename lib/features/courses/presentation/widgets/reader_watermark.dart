import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

/// Who is reading, over each page of the file reader: «اسم الطالب - الرقم
/// الجامعي», once per page, so a photo or a phone recording of the screen
/// shows whose account the file was opened from.
///
/// Drawn on screen only (the file itself is never changed). One line across
/// the middle of the page, tilted and very faint, so the text under it stays
/// fully readable; it moves and zooms with the page.
class ReaderWatermark extends StatelessWidget {
  const ReaderWatermark({super.key, required this.size, required this.label});

  /// The page's size on screen.
  final Size size;

  /// What is written (see [labelFor]).
  final String label;

  /// Faint: the page's text stays fully readable through it.
  static const opacity = 0.11;

  /// «الاسم - الرقم الجامعي»; only the part that exists when one is missing
  /// (a guest has no university number). Empty when there is nothing.
  static String labelFor({String? name, String? universityNumber}) => [
    name,
    universityNumber,
  ].map((part) => (part ?? '').trim()).where((p) => p.isNotEmpty).join(' - ');

  @override
  Widget build(BuildContext context) {
    if (size.isEmpty || label.isEmpty) return const SizedBox.shrink();
    // Along the page's diagonal, a little shorter than it.
    final angle = -math.atan2(size.height, size.width);
    final diagonal = math.sqrt(
      size.width * size.width + size.height * size.height,
    );
    return IgnorePointer(
      child: RepaintBoundary(
        child: ClipRect(
          child: SizedBox.fromSize(
            size: size,
            child: Center(
              child: Transform.rotate(
                angle: angle,
                child: SizedBox(
                  width: diagonal * 0.7,
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      label,
                      maxLines: 1,
                      textDirection: TextDirection.rtl,
                      style: GoogleFonts.cairo(
                        // Pages are white even in the dark theme.
                        color: Colors.black.withValues(alpha: opacity),
                        fontSize: size.width * 0.075,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
