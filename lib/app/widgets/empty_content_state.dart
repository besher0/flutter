import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../core/platform/app_layout.dart';
import '../../core/theme/app_colors.dart';

/// What a list is empty of; picks the drawing.
enum EmptyContentKind { lessons, files, videos, bundles }

/// An empty course or lesson tab: a drawing in Coursaty's colours (teal,
/// amber sparkles), a title and an optional line under it.
///
/// The drawings are inline SVG coloured from the theme, so they follow dark
/// mode. Scrollable and centred in whatever height the tab gives it (the
/// lesson tabs sit in a `NestedScrollView`).
class EmptyContentState extends StatelessWidget {
  const EmptyContentState({
    super.key,
    required this.kind,
    required this.title,
    this.message,
    this.footer,
  });

  final EmptyContentKind kind;
  final String title;
  final String? message;

  /// Below the message (e.g. the teacher's «اضغط زر +» hint).
  final Widget? footer;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final svg = emptyContentSvg(
      kind,
      primary: scheme.primary,
      accent: AppColors.secondary,
      surface: scheme.surface,
    );
    final width = AppLayout.isLargeScreen ? 240.0 : 190.0;
    return LayoutBuilder(
      builder: (context, constraints) {
        const padding = 24.0;
        final minHeight = constraints.maxHeight.isFinite
            ? math.max(0.0, constraints.maxHeight - padding * 2)
            : 0.0;
        return SingleChildScrollView(
          padding: const EdgeInsets.all(padding),
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: minHeight),
            child: Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  SvgPicture.string(
                    svg,
                    width: width,
                    height: width * 0.8,
                    excludeFromSemantics: true,
                  ),
                  const SizedBox(height: 14),
                  Text(
                    title,
                    textAlign: TextAlign.center,
                    style: GoogleFonts.cairo(
                      fontSize: 17,
                      fontWeight: FontWeight.w700,
                      color: scheme.onSurface,
                      height: 1.4,
                    ),
                  ),
                  if (message != null) ...[
                    const SizedBox(height: 4),
                    Text(
                      message!,
                      textAlign: TextAlign.center,
                      style: GoogleFonts.cairo(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w500,
                        color: scheme.onSurface.withValues(alpha: 0.6),
                        height: 1.5,
                      ),
                    ),
                  ],
                  if (footer != null) ...[const SizedBox(height: 4), footer!],
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

String _hex(Color color) =>
    '#${(color.toARGB32() & 0xFFFFFF).toRadixString(16).padLeft(6, '0')}';

/// The drawing for [kind] (viewBox 200×160), in the given colours.
@visibleForTesting
String emptyContentSvg(
  EmptyContentKind kind, {
  required Color primary,
  required Color accent,
  required Color surface,
}) {
  final p = _hex(primary);
  final a = _hex(accent);
  final s = _hex(surface);

  // A soft teal halo, its shadow, amber sparkles and a few dots: the same
  // frame for the three drawings.
  final frame =
      '''
<ellipse cx="100" cy="84" rx="74" ry="64" fill="$p" fill-opacity="0.08"/>
<ellipse cx="100" cy="146" rx="50" ry="5" fill="$p" fill-opacity="0.10"/>
<path d="M162 22 L165.5 30.5 L174 34 L165.5 37.5 L162 46 L158.5 37.5 L150 34 L158.5 30.5 Z" fill="$a"/>
<path d="M38 30 L40 35 L45 37 L40 39 L38 44 L36 39 L31 37 L36 35 Z" fill="$a" fill-opacity="0.75"/>
<circle cx="30" cy="104" r="3" fill="$p" fill-opacity="0.30"/>
<circle cx="172" cy="112" r="4" fill="$a" fill-opacity="0.55"/>
<circle cx="150" cy="140" r="2.5" fill="$p" fill-opacity="0.30"/>''';

  final body = switch (kind) {
    // An open book, empty dotted lines, an amber bookmark.
    EmptyContentKind.lessons =>
      '''
<path d="M42 58 V124 C64 119 86 121 100 131 C114 121 136 119 158 124 V58" fill="none" stroke="$p" stroke-opacity="0.35" stroke-width="2.5" stroke-linejoin="round"/>
<path d="M100 60 C86 50 66 47 48 51 V117 C66 113 86 115 100 125 Z" fill="$s" stroke="$p" stroke-width="3" stroke-linejoin="round"/>
<path d="M100 60 C114 50 134 47 152 51 V117 C134 113 114 115 100 125 Z" fill="$s" stroke="$p" stroke-width="3" stroke-linejoin="round"/>
<path d="M100 60 V125" stroke="$p" stroke-width="3" stroke-linecap="round"/>
<path d="M58 67 C70 64 80 65 90 69 M58 81 C70 78 80 79 90 83 M58 95 C68 92 76 93 84 96" fill="none" stroke="$p" stroke-opacity="0.30" stroke-width="3.5" stroke-linecap="round" stroke-dasharray="0.5 7"/>
<path d="M110 83 C120 79 130 78 142 80 M116 97 C124 93 132 92 142 94" fill="none" stroke="$p" stroke-opacity="0.30" stroke-width="3.5" stroke-linecap="round" stroke-dasharray="0.5 7"/>
<path d="M124 50 H138 V76 L131 69.5 L124 76 Z" fill="$a" stroke="$a" stroke-width="2" stroke-linejoin="round"/>''',
    // A PDF page with a folded corner over a second, tilted one; dotted
    // (empty) lines.
    EmptyContentKind.files =>
      '''
<g transform="rotate(-9 82 86)">
<rect x="50" y="42" width="64" height="86" rx="9" fill="$s" stroke="$p" stroke-opacity="0.35" stroke-width="2.5"/>
</g>
<path d="M84 36 H126 L148 58 V124 A8 8 0 0 1 140 132 H84 A8 8 0 0 1 76 124 V44 A8 8 0 0 1 84 36 Z" fill="$s" stroke="$p" stroke-width="3" stroke-linejoin="round"/>
<path d="M126 36 L148 58 H132 A6 6 0 0 1 126 52 Z" fill="$p" fill-opacity="0.14"/>
<path d="M126 37 V52 A6 6 0 0 0 132 58 H147" fill="none" stroke="$p" stroke-width="3" stroke-linejoin="round"/>
<rect x="64" y="62" width="40" height="22" rx="7" fill="$a"/>
<path d="M73 70 H95 M73 76.5 H87" stroke="$s" stroke-width="3" stroke-linecap="round"/>
<path d="M90 98 H134 M90 110 H126 M90 122 H112" fill="none" stroke="$p" stroke-opacity="0.30" stroke-width="3.5" stroke-linecap="round" stroke-dasharray="0.5 7"/>''',
    // A player: screen, play button, a progress bar with an amber knob.
    EmptyContentKind.videos =>
      '''
<rect x="44" y="40" width="112" height="82" rx="14" fill="$s" stroke="$p" stroke-width="3"/>
<rect x="53" y="49" width="94" height="50" rx="8" fill="$p" fill-opacity="0.12"/>
<circle cx="100" cy="74" r="16" fill="$p"/>
<path d="M95 66 L108.5 74 L95 82 Z" fill="$s" stroke="$s" stroke-width="2.5" stroke-linejoin="round"/>
<rect x="56" y="108" width="88" height="5" rx="2.5" fill="$p" fill-opacity="0.18"/>
<rect x="56" y="108" width="30" height="5" rx="2.5" fill="$a"/>
<circle cx="86" cy="110.5" r="6" fill="$a" stroke="$s" stroke-width="2.5"/>
<path d="M88 122 L82 134 M112 122 L118 134" stroke="$p" stroke-opacity="0.35" stroke-width="3" stroke-linecap="round"/>''',
    // A gift box: teal box and lid, an amber ribbon and bow.
    EmptyContentKind.bundles =>
      '''
<rect x="56" y="74" width="88" height="56" rx="9" fill="$s" stroke="$p" stroke-width="3"/>
<rect x="48" y="58" width="104" height="20" rx="7" fill="$s" stroke="$p" stroke-width="3"/>
<rect x="93" y="59.5" width="14" height="69" fill="$a"/>
<path d="M56 78 H144" stroke="$p" stroke-width="3"/>
<path d="M100 58 C93 42 75 40 78 51 C80 58 92 59 100 58 Z" fill="$a" fill-opacity="0.25" stroke="$a" stroke-width="3" stroke-linejoin="round"/>
<path d="M100 58 C107 42 125 40 122 51 C120 58 108 59 100 58 Z" fill="$a" fill-opacity="0.25" stroke="$a" stroke-width="3" stroke-linejoin="round"/>
<path d="M66 96 H84 M66 108 H80 M116 96 H134 M120 108 H134" fill="none" stroke="$p" stroke-opacity="0.30" stroke-width="3.5" stroke-linecap="round" stroke-dasharray="0.5 7"/>''',
  };

  return '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 200 160">'
      '$frame$body</svg>';
}
