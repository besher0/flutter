import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:path_provider/path_provider.dart';

import '../../../my_downloads/data/services/secure_file_store.dart';

enum NoteTool { pen, highlighter, text, eraser }

/// One stroke of the student's notes, in page fractions (0–1 from the top
/// left), so it stays in place at any zoom and on any screen.
@immutable
class NoteStroke {
  const NoteStroke({
    required this.color,
    required this.width,
    required this.highlighter,
    required this.points,
  });

  /// ARGB.
  final int color;

  /// A fraction of the page width.
  final double width;
  final bool highlighter;
  final List<Offset> points;

  NoteStroke withPoint(Offset point) => NoteStroke(
    color: color,
    width: width,
    highlighter: highlighter,
    points: [...points, point],
  );

  Map<String, Object> toJson() => {
    'c': color,
    'w': width,
    'h': highlighter,
    'p': [
      for (final point in points) ...[
        double.parse(point.dx.toStringAsFixed(4)),
        double.parse(point.dy.toStringAsFixed(4)),
      ],
    ],
  };

  factory NoteStroke.fromJson(Map<String, dynamic> json) {
    final raw = (json['p'] as List).cast<num>();
    return NoteStroke(
      color: json['c'] as int,
      width: (json['w'] as num).toDouble(),
      highlighter: json['h'] == true,
      points: [
        for (var i = 0; i + 1 < raw.length; i += 2)
          Offset(raw[i].toDouble(), raw[i + 1].toDouble()),
      ],
    );
  }
}

/// A typed note: text placed on the page at [anchor] (page fractions), its
/// start corner: the top right for Arabic text, the top left otherwise.
@immutable
class NoteText {
  const NoteText({
    required this.text,
    required this.anchor,
    required this.size,
    required this.color,
  });

  final String text;
  final Offset anchor;

  /// Font size as a fraction of the page width.
  final double size;

  /// ARGB.
  final int color;

  bool get rtl => RegExp('[؀-ۿ]').hasMatch(text);

  NoteText withText(String value) =>
      NoteText(text: value, anchor: anchor, size: size, color: color);

  /// Laid out for a page [pageWidth] wide: the text wraps at the page edge.
  TextPainter layout(double pageWidth) {
    final room = rtl ? anchor.dx : 1 - anchor.dx;
    return TextPainter(
      text: TextSpan(
        text: text,
        style: GoogleFonts.cairo(
          fontSize: size * pageWidth,
          fontWeight: FontWeight.w600,
          color: Color(color),
          height: 1.35,
        ),
      ),
      textDirection: rtl ? TextDirection.rtl : TextDirection.ltr,
      textAlign: TextAlign.start,
    )..layout(maxWidth: (room * pageWidth).clamp(20.0, pageWidth));
  }

  /// The text's box on a [page]-sized page.
  Rect bounds(Size page) {
    final painter = layout(page.width);
    final top = anchor.dy * page.height;
    final x = anchor.dx * page.width;
    final left = rtl ? x - painter.width : x;
    final rect = Rect.fromLTWH(left, top, painter.width, painter.height);
    painter.dispose();
    return rect;
  }

  Map<String, Object> toJson() => {
    't': text,
    'x': double.parse(anchor.dx.toStringAsFixed(4)),
    'y': double.parse(anchor.dy.toStringAsFixed(4)),
    's': size,
    'c': color,
  };

  factory NoteText.fromJson(Map<String, dynamic> json) => NoteText(
    text: json['t'] as String,
    anchor: Offset(
      (json['x'] as num).toDouble(),
      (json['y'] as num).toDouble(),
    ),
    size: (json['s'] as num).toDouble(),
    color: json['c'] as int,
  );
}

/// A file's notes: strokes and typed texts per page, with undo/redo, saved
/// encrypted per account and file (`secure_notes/<account>/<fileId>.cnote`).
/// The PDF itself is never changed.
class PdfNotesController extends ChangeNotifier {
  PdfNotesController({required this.fileId, required this.account});

  final String fileId;
  final String account;

  final Map<int, List<NoteStroke>> _pages = {};
  final Map<int, List<NoteText>> _texts = {};
  final List<_Edit> _undo = [];
  final List<_Edit> _redo = [];
  NoteStroke? _drawing;
  int? _drawingPage;
  Timer? _saveTimer;
  bool _dirty = false;

  NoteTool tool = NoteTool.pen;
  int color = penColors.first;
  double penWidth = 0.004;
  double textSize = textSizes[1];

  static const penColors = [
    0xFF1F2937, // ink
    0xFF1F6366, // teal
    0xFFC62828, // red
    0xFF1565C0, // blue
    0xFF2E7D32, // green
  ];
  static const highlightColors = [
    0xFFFFEB3B, // yellow
    0xFF80DEEA, // cyan
    0xFFA5D6A7, // green
    0xFFF48FB1, // pink
  ];

  /// Typed text sizes (fractions of the page width): small, medium, large.
  static const textSizes = [0.016, 0.022, 0.03];

  bool get canUndo => _undo.isNotEmpty;
  bool get canRedo => _redo.isNotEmpty;
  bool get isEmpty =>
      _pages.values.every((strokes) => strokes.isEmpty) &&
      _texts.values.every((texts) => texts.isEmpty);

  List<NoteStroke> strokesOf(int page) => [
    ...?_pages[page],
    if (_drawingPage == page && _drawing != null) _drawing!,
  ];

  List<NoteText> textsOf(int page) => List.unmodifiable(_texts[page] ?? []);

  void selectTool(NoteTool next) {
    tool = next;
    if (next == NoteTool.highlighter && !highlightColors.contains(color)) {
      color = highlightColors.first;
    } else if (next != NoteTool.highlighter && !penColors.contains(color)) {
      color = penColors.first;
    }
    notifyListeners();
  }

  void selectColor(int next) {
    color = next;
    notifyListeners();
  }

  void selectWidth(double next) {
    penWidth = next;
    notifyListeners();
  }

  void selectTextSize(double next) {
    textSize = next;
    notifyListeners();
  }

  // -------------------------------------------------------------- drawing

  void start(int page, Offset point, {Size? pageSize}) {
    if (tool == NoteTool.eraser) {
      _erase(page, point, pageSize);
      return;
    }
    if (tool == NoteTool.text) return;
    final highlighter = tool == NoteTool.highlighter;
    _drawingPage = page;
    _drawing = NoteStroke(
      color: highlighter ? (color & 0x00FFFFFF) | 0x66000000 : color,
      width: highlighter ? penWidth * 5 : penWidth,
      highlighter: highlighter,
      points: [point],
    );
    notifyListeners();
  }

  void move(int page, Offset point, {Size? pageSize}) {
    if (tool == NoteTool.eraser) {
      _erase(page, point, pageSize);
      return;
    }
    if (_drawing == null || page != _drawingPage) return;
    _drawing = _drawing!.withPoint(point);
    notifyListeners();
  }

  void end() {
    final stroke = _drawing;
    final page = _drawingPage;
    _drawing = null;
    _drawingPage = null;
    if (stroke == null || page == null) return;
    (_pages[page] ??= []).add(stroke);
    _record(_Edit(page, addedStrokes: [stroke]));
  }

  void _erase(int page, Offset point, Size? pageSize) {
    final strokes = _pages[page];
    const radius = 0.015;
    if (strokes != null) {
      final hit = strokes
          .where(
            (stroke) => stroke.points.any(
              (p) => (p - point).distanceSquared < radius * radius,
            ),
          )
          .toList();
      for (final stroke in hit) {
        strokes.remove(stroke);
        _record(_Edit(page, removedStrokes: [stroke]));
      }
    }
    if (pageSize != null) {
      final text = textAt(page, point, pageSize);
      if (text != null) removeText(page, text);
    }
  }

  // --------------------------------------------------------------- texts

  /// The typed text under [point] on a [pageSize] page, if any.
  NoteText? textAt(int page, Offset point, Size pageSize) {
    final at = Offset(point.dx * pageSize.width, point.dy * pageSize.height);
    for (final text in (_texts[page] ?? const <NoteText>[]).reversed) {
      if (text.bounds(pageSize).inflate(6).contains(at)) return text;
    }
    return null;
  }

  void addText(int page, Offset anchor, String value) {
    final text = NoteText(
      text: value,
      anchor: anchor,
      size: textSize,
      color: color,
    );
    (_texts[page] ??= []).add(text);
    _record(_Edit(page, addedTexts: [text]));
  }

  void replaceText(int page, NoteText old, String value) {
    final list = _texts[page];
    final index = list?.indexOf(old) ?? -1;
    if (list == null || index < 0) return;
    final next = old.withText(value);
    list[index] = next;
    _record(_Edit(page, addedTexts: [next], removedTexts: [old]));
  }

  void removeText(int page, NoteText text) {
    if (!(_texts[page]?.remove(text) ?? false)) return;
    _record(_Edit(page, removedTexts: [text]));
  }

  void clearPage(int page) {
    final strokes = List.of(_pages[page] ?? const <NoteStroke>[]);
    final texts = List.of(_texts[page] ?? const <NoteText>[]);
    if (strokes.isEmpty && texts.isEmpty) return;
    _pages[page]?.clear();
    _texts[page]?.clear();
    _record(_Edit(page, removedStrokes: strokes, removedTexts: texts));
  }

  void undo() {
    if (_undo.isEmpty) return;
    final edit = _undo.removeLast();
    edit.revert(_pages, _texts);
    _redo.add(edit);
    _changed();
  }

  void redo() {
    if (_redo.isEmpty) return;
    final edit = _redo.removeLast();
    edit.apply(_pages, _texts);
    _undo.add(edit);
    _changed();
  }

  void _record(_Edit edit) {
    _undo.add(edit);
    _redo.clear();
    _changed();
  }

  void _changed() {
    _dirty = true;
    notifyListeners();
    _saveTimer?.cancel();
    _saveTimer = Timer(const Duration(milliseconds: 800), save);
  }

  // -------------------------------------------------------------- storage

  Future<String> _path() async {
    final dir = await getApplicationSupportDirectory();
    final sep = Platform.pathSeparator;
    return '${dir.path}${sep}secure_notes$sep$account$sep$fileId.cnote';
  }

  Future<void> load() async {
    try {
      final path = await _path();
      if (!await File(path).exists()) return;
      final plain = await SecureFileStore.instance.read(path);
      final json = jsonDecode(utf8.decode(plain)) as Map<String, dynamic>;
      _pages.clear();
      _texts.clear();
      for (final entry in (json['pages'] as Map<String, dynamic>).entries) {
        _pages[int.parse(entry.key)] = [
          for (final raw in entry.value as List)
            NoteStroke.fromJson(raw as Map<String, dynamic>),
        ];
      }
      // Typed texts (since version 2 of the file).
      for (final entry
          in ((json['texts'] as Map<String, dynamic>?) ?? const {}).entries) {
        _texts[int.parse(entry.key)] = [
          for (final raw in entry.value as List)
            NoteText.fromJson(raw as Map<String, dynamic>),
        ];
      }
      notifyListeners();
    } catch (error) {
      debugPrint('[Notes] could not read notes: $error');
    }
  }

  Future<void> save() async {
    _saveTimer?.cancel();
    if (!_dirty) return;
    _dirty = false;
    try {
      final json = {
        'v': 2,
        'pages': {
          for (final entry in _pages.entries)
            if (entry.value.isNotEmpty)
              '${entry.key}': [for (final s in entry.value) s.toJson()],
        },
        'texts': {
          for (final entry in _texts.entries)
            if (entry.value.isNotEmpty)
              '${entry.key}': [for (final t in entry.value) t.toJson()],
        },
      };
      final path = await _path();
      await File(path).parent.create(recursive: true);
      await SecureFileStore.instance.writeAll(
        path,
        utf8.encode(jsonEncode(json)),
      );
    } catch (error) {
      _dirty = true;
      debugPrint('[Notes] could not save notes: $error');
    }
  }

  @override
  void dispose() {
    _saveTimer?.cancel();
    unawaited(save());
    super.dispose();
  }
}

/// One undoable change on a page: what it added and what it removed.
class _Edit {
  _Edit(
    this.page, {
    this.addedStrokes = const [],
    this.removedStrokes = const [],
    this.addedTexts = const [],
    this.removedTexts = const [],
  });

  final int page;
  final List<NoteStroke> addedStrokes;
  final List<NoteStroke> removedStrokes;
  final List<NoteText> addedTexts;
  final List<NoteText> removedTexts;

  void apply(
    Map<int, List<NoteStroke>> strokes,
    Map<int, List<NoteText>> texts,
  ) {
    final s = strokes[page] ??= [];
    s
      ..removeWhere(removedStrokes.contains)
      ..addAll(addedStrokes);
    final t = texts[page] ??= [];
    t
      ..removeWhere(removedTexts.contains)
      ..addAll(addedTexts);
  }

  void revert(
    Map<int, List<NoteStroke>> strokes,
    Map<int, List<NoteText>> texts,
  ) {
    final s = strokes[page] ??= [];
    s
      ..removeWhere(addedStrokes.contains)
      ..addAll(removedStrokes);
    final t = texts[page] ??= [];
    t
      ..removeWhere(addedTexts.contains)
      ..addAll(removedTexts);
  }
}

/// Draws one page's strokes and typed texts over the page image.
class PdfNotesPainter extends CustomPainter {
  PdfNotesPainter(this.controller, this.page) : super(repaint: controller);

  final PdfNotesController controller;
  final int page;

  @override
  void paint(Canvas canvas, Size size) {
    for (final stroke in controller.strokesOf(page)) {
      final paint = Paint()
        ..color = Color(stroke.color)
        ..strokeWidth = stroke.width * size.width
        ..style = PaintingStyle.stroke
        ..strokeCap = stroke.highlighter ? StrokeCap.square : StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..blendMode = stroke.highlighter
            ? BlendMode.multiply
            : BlendMode.srcOver;
      final points = [
        for (final p in stroke.points)
          Offset(p.dx * size.width, p.dy * size.height),
      ];
      if (points.length == 1) {
        canvas.drawPoints(PointMode.points, points, paint);
        continue;
      }
      final path = Path()..moveTo(points.first.dx, points.first.dy);
      for (var i = 1; i < points.length; i++) {
        // Smooth: through the midpoints.
        final mid = Offset.lerp(points[i - 1], points[i], 0.5)!;
        path.quadraticBezierTo(
          points[i - 1].dx,
          points[i - 1].dy,
          mid.dx,
          mid.dy,
        );
      }
      path.lineTo(points.last.dx, points.last.dy);
      canvas.drawPath(path, paint);
    }
    for (final text in controller.textsOf(page)) {
      final painter = text.layout(size.width);
      final box = text.bounds(size);
      painter.paint(canvas, box.topLeft);
      painter.dispose();
    }
  }

  @override
  bool shouldRepaint(PdfNotesPainter oldDelegate) => oldDelegate.page != page;
}
