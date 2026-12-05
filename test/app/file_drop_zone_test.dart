import 'dart:io';

import 'package:coursaty_student_and_teacher/app/widgets/file_drop_zone.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:image_picker/image_picker.dart';

void main() {
  late Directory dir;
  String make(String name, {int bytes = 10}) {
    final file = File('${dir.path}${Platform.pathSeparator}$name')
      ..writeAsBytesSync(List.filled(bytes, 1));
    return file.path;
  }

  setUpAll(() => GoogleFonts.config.allowRuntimeFetching = false);
  setUp(() => dir = Directory.systemTemp.createTempSync('drop_zone_'));
  tearDown(() => dir.deleteSync(recursive: true));

  group('what a drop accepts', () {
    test('one video of a known format, any case', () {
      expect(dropRejection(DropFileKind.video, [make('a.MP4')]), isNull);
      expect(dropRejection(DropFileKind.video, [make('b.mkv')]), isNull);
      expect(dropRejection(DropFileKind.video, [make('c.mov')]), isNull);
    });

    test('the video page refuses a pdf, an image or a file without type', () {
      for (final name in ['a.pdf', 'b.png', 'c', 'd.']) {
        expect(dropRejection(DropFileKind.video, [make(name)]), isNotNull);
      }
    });

    test('the file page takes a pdf only', () {
      expect(dropRejection(DropFileKind.pdf, [make('notes.PDF')]), isNull);
      expect(dropRejection(DropFileKind.pdf, [make('notes.docx')]), isNotNull);
      expect(dropRejection(DropFileKind.pdf, [make('v.mp4')]), isNotNull);
    });

    test('several files, a folder or an empty file are refused', () {
      expect(
        dropRejection(DropFileKind.pdf, [make('a.pdf'), make('b.pdf')]),
        contains('واحداً'),
      );
      final folder = Directory('${dir.path}/videos.mp4')..createSync();
      expect(
        dropRejection(DropFileKind.video, [folder.path]),
        contains('مجلد'),
      );
      expect(
        dropRejection(DropFileKind.video, [make('empty.mp4', bytes: 0)]),
        isNotNull,
      );
    });
  });

  Widget host(Widget child) => MaterialApp(
    home: Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        body: Center(child: SizedBox(width: 600, child: child)),
      ),
    ),
  );

  testWidgets('empty zone offers drag and the picker button', (tester) async {
    var picked = 0;
    await tester.pumpWidget(
      host(
        FileDropZone(
          kind: DropFileKind.video,
          file: null,
          onFile: (_) {},
          onPick: () => picked++,
        ),
      ),
    );
    expect(find.text('اسحب الفيديو وأفلته هنا'), findsOneWidget);
    await tester.tap(find.text('اختيار الفيديو من الجهاز'));
    expect(picked, 1);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a chosen file shows its name with change and remove; an '
      'upload locks it', (tester) async {
    final path = make('lesson.pdf', bytes: 2048);
    var cleared = false;
    await tester.pumpWidget(
      host(
        FileDropZone(
          kind: DropFileKind.pdf,
          file: XFile(path),
          onFile: (_) {},
          onPick: () {},
          onClear: () => cleared = true,
        ),
      ),
    );
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 50)),
    );
    await tester.pump();
    expect(find.text('lesson'), findsOneWidget);
    expect(find.textContaining('PDF'), findsOneWidget);
    expect(find.text('تغيير'), findsOneWidget);
    await tester.tap(find.byTooltip('إزالة'));
    expect(cleared, isTrue);

    await tester.pumpWidget(
      host(
        FileDropZone(
          kind: DropFileKind.video,
          file: XFile(path),
          onFile: (_) {},
          onPick: () {},
          onClear: () {},
          lockedReason: 'جارٍ الرفع',
        ),
      ),
    );
    expect(find.text('تغيير'), findsNothing);
    expect(find.byTooltip('إزالة'), findsNothing);
    expect(find.text('جارٍ الرفع'), findsOneWidget);
  });
}
