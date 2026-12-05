import 'dart:ui';

import 'package:coursaty_student_and_teacher/features/courses/presentation/widgets/pdf_notes.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';

void main() {
  PdfNotesController notes() =>
      PdfNotesController(fileId: 'file-1', account: 'student-1');

  void line(PdfNotesController n, int page, Offset a, Offset b) {
    n.start(page, a);
    n.move(page, Offset.lerp(a, b, 0.5)!);
    n.move(page, b);
    n.end();
  }

  test('a stroke lands on its page, with undo and redo', () {
    final n = notes();
    line(n, 2, const Offset(0.1, 0.1), const Offset(0.5, 0.1));

    expect(n.strokesOf(2), hasLength(1));
    expect(n.strokesOf(2).single.points, hasLength(3));
    expect(n.strokesOf(1), isEmpty);

    n.undo();
    expect(n.strokesOf(2), isEmpty);
    n.redo();
    expect(n.strokesOf(2), hasLength(1));
  });

  test('the highlighter is see-through and wider', () {
    final n = notes()..selectTool(NoteTool.highlighter);
    line(n, 1, const Offset(0.2, 0.2), const Offset(0.6, 0.2));

    final stroke = n.strokesOf(1).single;
    expect(stroke.highlighter, isTrue);
    expect(Color(stroke.color).a, lessThan(1));
    expect(stroke.width, greaterThan(n.penWidth));
  });

  test('the eraser removes the stroke it touches, undoably', () {
    final n = notes();
    line(n, 1, const Offset(0.1, 0.5), const Offset(0.9, 0.5));
    line(n, 1, const Offset(0.1, 0.9), const Offset(0.9, 0.9));

    n.selectTool(NoteTool.eraser);
    n.start(1, const Offset(0.5, 0.505));
    n.end();

    expect(n.strokesOf(1), hasLength(1));
    n.undo();
    expect(n.strokesOf(1), hasLength(2));
  });

  test('clearing a page can be undone', () {
    final n = notes();
    line(n, 3, const Offset(0.1, 0.1), const Offset(0.2, 0.2));
    line(n, 3, const Offset(0.3, 0.3), const Offset(0.4, 0.4));
    n.clearPage(3);
    expect(n.strokesOf(3), isEmpty);
    n.undo();
    expect(n.strokesOf(3), hasLength(2));
  });

  test('strokes survive the saved format', () {
    const stroke = NoteStroke(
      color: 0xFF1565C0,
      width: 0.004,
      highlighter: false,
      points: [Offset(0.12345, 0.5), Offset(0.9, 0.25)],
    );
    final back = NoteStroke.fromJson(stroke.toJson());
    expect(back.color, stroke.color);
    expect(back.width, stroke.width);
    expect(back.points.first.dx, closeTo(0.1235, 0.0001));
    expect(back.points.last, const Offset(0.9, 0.25));
  });

  group('typed text', () {
    setUpAll(() => GoogleFonts.config.allowRuntimeFetching = false);

    const page = Size(600, 850);

    testWidgets('added at the clicked point, edited and removed with undo', (
      tester,
    ) async {
      final n = notes()..selectTool(NoteTool.text);
      n.addText(1, const Offset(0.9, 0.2), 'ملاحظة مهمة');
      final text = n.textsOf(1).single;
      expect(text.rtl, isTrue);
      expect(text.size, n.textSize);

      n.replaceText(1, text, 'ملاحظة معدّلة');
      expect(n.textsOf(1).single.text, 'ملاحظة معدّلة');
      n.undo();
      expect(n.textsOf(1).single.text, 'ملاحظة مهمة');
      n.redo();
      n.removeText(1, n.textsOf(1).single);
      expect(n.textsOf(1), isEmpty);
      n.undo();
      expect(n.textsOf(1).single.text, 'ملاحظة معدّلة');
      // Lets the notes' auto-save timer run out.
      await tester.pump(const Duration(seconds: 1));
    });

    testWidgets('found under the pointer; the eraser removes it', (
      tester,
    ) async {
      final n = notes()..selectTool(NoteTool.text);
      n.addText(1, const Offset(0.1, 0.3), 'Note');
      expect(n.textAt(1, const Offset(0.12, 0.31), page), isNotNull);
      expect(n.textAt(1, const Offset(0.8, 0.8), page), isNull);

      n
        ..selectTool(NoteTool.eraser)
        ..start(1, const Offset(0.12, 0.31), pageSize: page);
      expect(n.textsOf(1), isEmpty);
      n.undo();
      expect(n.textsOf(1), hasLength(1));
      // Lets the notes' auto-save timer run out.
      await tester.pump(const Duration(seconds: 1));
    });

    testWidgets('clearing the page takes the texts too', (tester) async {
      final n = notes()..selectTool(NoteTool.text);
      n.addText(2, const Offset(0.5, 0.5), 'نص');
      line(
        n..selectTool(NoteTool.pen),
        2,
        const Offset(0.1, 0.1),
        const Offset(0.4, 0.1),
      );
      n.clearPage(2);
      expect(n.isEmpty, isTrue);
      n.undo();
      expect(n.textsOf(2), hasLength(1));
      expect(n.strokesOf(2), hasLength(1));
      // Lets the notes' auto-save timer run out.
      await tester.pump(const Duration(seconds: 1));
    });

    testWidgets('texts survive the saved format', (tester) async {
      final text = NoteText(
        text: 'سطر\nسطر ثانٍ',
        anchor: const Offset(0.75, 0.4),
        size: 0.03,
        color: 0xFFC62828,
      );
      final back = NoteText.fromJson(text.toJson());
      expect(back.text, text.text);
      expect(back.anchor, text.anchor);
      expect(back.size, text.size);
      expect(back.color, text.color);
      // Lets the notes' auto-save timer run out.
      await tester.pump(const Duration(seconds: 1));
    });
  });
}
