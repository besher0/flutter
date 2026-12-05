import 'package:coursaty_student_and_teacher/features/courses/presentation/widgets/reader_watermark.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';

void main() {
  test('the mark reads «name - university number»', () {
    expect(
      ReaderWatermark.labelFor(name: ' يمان قرطل ', universityNumber: '2021'),
      'يمان قرطل - 2021',
    );
    // A guest (no number) or a missing name: only what exists.
    expect(ReaderWatermark.labelFor(name: 'ضيف كورساتي'), 'ضيف كورساتي');
    expect(ReaderWatermark.labelFor(universityNumber: '2021'), '2021');
    expect(ReaderWatermark.labelFor(name: '', universityNumber: ' '), '');
  });

  testWidgets('one line per page, nothing when there is no label', (
    tester,
  ) async {
    GoogleFonts.config.allowRuntimeFetching = false;
    await tester.pumpWidget(
      const MaterialApp(
        home: Stack(
          children: [
            ReaderWatermark(size: Size(600, 850), label: 'يمان قرطل - 2021'),
          ],
        ),
      ),
    );
    expect(find.text('يمان قرطل - 2021'), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.pumpWidget(
      const MaterialApp(
        home: ReaderWatermark(size: Size(600, 850), label: ''),
      ),
    );
    expect(find.byType(Text), findsNothing);
  });
}
