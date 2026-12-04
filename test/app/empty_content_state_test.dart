import 'package:coursaty_student_and_teacher/app/widgets/empty_content_state.dart';
import 'package:coursaty_student_and_teacher/core/theme/app_colors.dart';
import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  for (final kind in EmptyContentKind.values) {
    for (final dark in [false, true]) {
      test(
        'the $kind drawing is a valid SVG (${dark ? 'dark' : 'light'})',
        () async {
          final svg = emptyContentSvg(
            kind,
            primary: dark ? AppColors.darkPrimary : AppColors.primary,
            accent: AppColors.secondary,
            surface: dark ? AppColors.darkSurface : AppColors.surface,
          );
          // The theme's colours, not a placeholder.
          expect(svg, contains(dark ? '#2a8c90' : '#1f6366'));
          expect(svg, contains('#eca541'));
          final picture = await vg.loadPicture(SvgStringLoader(svg), null);
          expect(picture.size, const Size(200, 160));
          picture.picture.dispose();
        },
      );
    }
  }

  testWidgets('shows the title and message, centred in a short tab', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: SizedBox(
            height: 220,
            child: EmptyContentState(
              kind: EmptyContentKind.lessons,
              title: 'لا تتوفر دروس في هذا الكورس بعد',
              message: 'ستظهر الدروس هنا فور إضافتها',
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    expect(find.text('لا تتوفر دروس في هذا الكورس بعد'), findsOneWidget);
    expect(find.text('ستظهر الدروس هنا فور إضافتها'), findsOneWidget);
    // Taller than the tab: it scrolls instead of overflowing.
    expect(tester.takeException(), isNull);
  });
}
