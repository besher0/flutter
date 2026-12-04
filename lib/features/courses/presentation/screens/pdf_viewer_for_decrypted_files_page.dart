import 'dart:io';
import '../widgets/reader_watermark.dart';
import '../../../../core/platform/app_layout.dart';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get_it/get_it.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:pdfrx/pdfrx.dart';

import '../../../../core/platform/app_platform.dart';
import '../../../../core/security/secure_student_content.dart';
import '../../../../core/storage/prefs_repository.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../my_downloads/data/services/secure_file_store.dart';
import '../../data/model/lecture_details_model.dart' show FileElement;
import '../../data/services/file_access_service.dart';
import '../widgets/pdf_notes.dart';

/// The lecture file reader (students, guests and teachers; phones and
/// Windows). The PDF is only ever in memory:
/// - a download is decrypted from its encrypted copy;
/// - online, it is read through an access session straight into memory.
/// Zoom, page navigation, and the student's notes (pen, highlighter, eraser,
/// colours, undo/redo), saved encrypted per account and file.
class LectureViewer extends StatefulWidget
    implements CollapsibleDesktopSidebar {
  final FileElement lecture;

  /// The downloaded copy; ignored when [fromNetwork].
  final String filePath;
  final bool fromNetwork;

  const LectureViewer({
    super.key,
    required this.lecture,
    required this.filePath,
    this.fromNetwork = false,
  });

  @override
  State<LectureViewer> createState() => _LectureViewerState();
}

class _LectureViewerState extends State<LectureViewer> {
  ScreenCaptureLease? _captureLease;
  final _viewer = PdfViewerController();
  late final PdfNotesController _notes;
  late final Future<Uint8List> _document = _load();

  bool _drawing = false;
  int _page = 1;
  int _pageCount = 0;

  String get _title =>
      widget.lecture.fileName ??
      widget.filePath.split(RegExp(r'[\\/]')).last.split('.').first;

  @override
  void initState() {
    super.initState();
    _captureLease = StudentContentProtection.claim();
    final prefs = GetIt.I<PrefsRepository>();
    _notes = PdfNotesController(
      fileId:
          widget.lecture.id ?? widget.lecture.downloadKey.hashCode.toString(),
      account: prefs.isGuest ? 'guest' : (prefs.userId ?? 'guest'),
    )..load();
    if (AppPlatform.isMobile) {
      SystemChrome.setPreferredOrientations([
        DeviceOrientation.portraitUp,
        DeviceOrientation.landscapeLeft,
        DeviceOrientation.landscapeRight,
      ]);
    }
  }

  @override
  void dispose() {
    _keys.dispose();
    _captureLease?.release();
    _notes.dispose();
    if (AppPlatform.isMobile) {
      SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
    }
    super.dispose();
  }

  Future<Uint8List> _load() async {
    if (widget.fromNetwork) {
      final access = await FileAccessService.open(widget.lecture);
      final response = await GetIt.I<Dio>().get<List<int>>(
        access.url,
        options: Options(
          responseType: ResponseType.bytes,
          headers: access.headers,
        ),
      );
      return Uint8List.fromList(response.data ?? const []);
    }
    final path = widget.filePath;
    if (!await File(path).exists()) {
      throw const FileSystemException('الملف المحلي غير متوفر');
    }
    // Old plain download not yet encrypted (it will be on the next start).
    if (!await SecureFileStore.isEncrypted(path)) {
      return File(path).readAsBytes();
    }
    final data = await SecureFileStore.instance.read(path);
    // Decrypted with a key that is not the one it was stored with (the
    // device's key store was reset or moved): the bytes are noise, which
    // the viewer reported as «No password supplied» in English.
    if (!looksLikePdf(data)) throw const UnreadableDownloadException();
    return data;
  }

  PdfDocumentRef? _documentRef;
  static int _opens = 0;

  /// The whole file handed to PDFium in memory. ⚠️ `PdfViewer.data` reads a
  /// file over 1 MB piece by piece through callbacks from PDFium's worker;
  /// reopening such a file left every page blank (only the notes drawn).
  /// Each open also gets its own name, so it never meets the previous one.
  PdfDocumentRef _memoryDocument(Uint8List data) => PdfDocumentRefCustom(
    fileSize: data.length,
    maxSizeToCacheOnMemory: data.length,
    sourceName: 'lecture-file-${widget.lecture.downloadKey}-${++_opens}',
    read: (buffer, position, size) {
      final end = (position + size).clamp(0, data.length);
      if (position >= end) return 0;
      buffer.setRange(0, end - position, data, position);
      return end - position;
    },
  );

  /// «الاسم - الرقم الجامعي» over the pages, for students and guests
  /// (teachers read their own files without it). Empty: no mark.
  late final String _watermark = () {
    final prefs = GetIt.I<PrefsRepository>();
    if (prefs.isTeacher) return '';
    return ReaderWatermark.labelFor(
      name: prefs.name,
      universityNumber: prefs.isGuest ? null : prefs.universityNumber,
    );
  }();

  /// Keyboard focus for the notes' shortcuts (Ctrl+Z / Ctrl+Y): taken back
  /// when editing starts, on a click on the page and after the text box.
  final _keys = FocusNode(debugLabel: 'reader notes');

  void _toggleDrawing() {
    setState(() => _drawing = !_drawing);
    if (_drawing) _keys.requestFocus();
  }

  Future<void> _goToPageDialog() async {
    if (_pageCount == 0) return;
    final controller = TextEditingController(text: '$_page');
    final page = await showDialog<int>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('الانتقال إلى صفحة'),
        content: TextField(
          controller: controller,
          autofocus: true,
          keyboardType: TextInputType.number,
          decoration: InputDecoration(hintText: '1 – $_pageCount'),
          onSubmitted: (value) => Navigator.pop(context, int.tryParse(value)),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('إلغاء'),
          ),
          FilledButton(
            onPressed: () =>
                Navigator.pop(context, int.tryParse(controller.text)),
            child: const Text('انتقال'),
          ),
        ],
      ),
    );
    if (page != null && page >= 1 && page <= _pageCount) {
      await _viewer.goToPage(pageNumber: page);
    }
  }

  /// Pointer → (page, position as page fractions, the page's size) for the
  /// notes.
  ({int page, Offset point, Size size})? _notePoint(Offset local) {
    if (!_viewer.isReady) return null;
    final hit = _viewer.getPdfPageHitTestResult(
      local,
      useDocumentLayoutCoordinates: false,
    );
    if (hit == null) return null;
    final page = hit.page;
    return (
      page: page.pageNumber,
      point: Offset(
        (hit.offset.x / page.width).clamp(0.0, 1.0),
        (1 - hit.offset.y / page.height).clamp(0.0, 1.0),
      ),
      size: Size(page.width, page.height),
    );
  }

  /// Text tool: where the pointer went down (a click, not a drag, types).
  Offset? _textDown;

  /// Text tool: type a new text at [point], or edit / delete the one there.
  Future<void> _editText(int page, Offset point, Size pageSize) async {
    final existing = _notes.textAt(page, point, pageSize);
    // The box owns its text controller: disposing it here, while the box was
    // still animating closed, crashed the reader.
    final result = await showDialog<String>(
      context: context,
      builder: (_) => _TextNoteDialog(initial: existing?.text),
    );
    _keys.requestFocus();
    if (result == null) return;
    final text = result.trim();
    if (existing != null) {
      text.isEmpty
          ? _notes.removeText(page, existing)
          : _notes.replaceText(page, existing, text);
    } else if (text.isNotEmpty) {
      _notes.addText(page, point, text);
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        appBar: AppBar(
          title: Text(
            _title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: GoogleFonts.cairo(fontSize: 17, fontWeight: FontWeight.w700),
          ),
          actions: [
            if (_pageCount > 0) ...[
              IconButton(
                tooltip: 'تصغير',
                onPressed: () => _viewer.zoomDown(),
                icon: const Icon(Icons.zoom_out_rounded),
              ),
              IconButton(
                tooltip: 'تكبير',
                onPressed: () => _viewer.zoomUp(),
                icon: const Icon(Icons.zoom_in_rounded),
              ),
              IconButton(
                tooltip: _drawing ? 'إنهاء الكتابة' : 'كتابة وتلوين',
                onPressed: _toggleDrawing,
                isSelected: _drawing,
                icon: const Icon(Icons.edit_note_rounded),
                selectedIcon: Icon(
                  Icons.edit_note_rounded,
                  color: scheme.primary,
                ),
              ),
            ],
            const SizedBox(width: 6),
          ],
        ),
        body: FutureBuilder<Uint8List>(
          future: _document,
          builder: (context, snapshot) {
            if (snapshot.hasError) {
              return _Message(
                icon: Icons.error_outline_rounded,
                text: switch (snapshot.error) {
                  FileSystemException() => 'الملف المحلي غير متوفر',
                  UnreadableDownloadException() =>
                    'تعذر فتح هذا الملف المحمّل على هذا الجهاز.\n'
                        'احذفه من التنزيلات ثم حمّله من جديد.',
                  _ => 'تعذر فتح الملف، تحقق من الاتصال وأعد المحاولة',
                },
              );
            }
            if (!snapshot.hasData) return const _Preparing();
            return Stack(
              children: [
                PdfViewer(
                  _documentRef ??= _memoryDocument(snapshot.data!),
                  controller: _viewer,
                  params: PdfViewerParams(
                    // A file the viewer cannot read: our message, not the
                    // viewer's own (English, with a stack trace).
                    errorBannerBuilder: (context, error, stackTrace, ref) =>
                        const _Message(
                          icon: Icons.error_outline_rounded,
                          text: 'تعذر عرض هذا الملف',
                        ),
                    // The viewer's keyboard focus is ours ([_keys]): taking
                    // it (edit mode, a click, after the text box) gives
                    // the viewer the keys.
                    keyHandlerParams: PdfViewerKeyHandlerParams(
                      focusNode: _keys,
                      autofocus: true,
                    ),
                    // While editing notes: Ctrl+Z undoes, Ctrl+Y and
                    // Ctrl+Shift+Z redo (the viewer has the keyboard
                    // focus, so it gets the keys first).
                    onKey: (params, key, isRealKeyPress) {
                      final keys = HardwareKeyboard.instance;
                      if (!_drawing || !keys.isControlPressed) return null;
                      if (key == LogicalKeyboardKey.keyZ) {
                        keys.isShiftPressed ? _notes.redo() : _notes.undo();
                        return true;
                      }
                      if (key == LogicalKeyboardKey.keyY) {
                        _notes.redo();
                        return true;
                      }
                      return null;
                    },
                    // While writing, the pen draws instead of moving the page.
                    panEnabled: !_drawing,
                    scaleEnabled: !_drawing,
                    backgroundColor: scheme.surfaceContainerHighest,
                    onViewerReady: (document, controller) => setState(() {
                      _pageCount = document.pages.length;
                      _page = controller.pageNumber ?? 1;
                    }),
                    onPageChanged: (page) {
                      if (page != null && page != _page) {
                        setState(() => _page = page);
                      }
                    },
                    pageOverlaysBuilder: (context, pageRect, page) => [
                      // Students and guests: who is reading, once per page
                      // (only drawn on screen; the file is not changed).
                      if (_watermark.isNotEmpty)
                        ReaderWatermark(size: pageRect.size, label: _watermark),
                      IgnorePointer(
                        child: CustomPaint(
                          size: pageRect.size,
                          painter: PdfNotesPainter(_notes, page.pageNumber),
                        ),
                      ),
                    ],
                    viewerOverlayBuilder: (context, size, handleLinkTap) => [
                      if (_drawing)
                        Positioned.fill(
                          child: MouseRegion(
                            cursor: _notes.tool == NoteTool.text
                                ? SystemMouseCursors.text
                                : SystemMouseCursors.precise,
                            child: Listener(
                              behavior: HitTestBehavior.opaque,
                              onPointerDown: (event) {
                                _keys.requestFocus();
                                if (_notes.tool == NoteTool.text) {
                                  _textDown = event.localPosition;
                                  return;
                                }
                                final at = _notePoint(event.localPosition);
                                if (at != null) {
                                  _notes.start(
                                    at.page,
                                    at.point,
                                    pageSize: at.size,
                                  );
                                }
                              },
                              onPointerMove: (event) {
                                final at = _notePoint(event.localPosition);
                                if (at != null) {
                                  _notes.move(
                                    at.page,
                                    at.point,
                                    pageSize: at.size,
                                  );
                                }
                              },
                              onPointerUp: (event) {
                                final down = _textDown;
                                _textDown = null;
                                if (_notes.tool == NoteTool.text) {
                                  if (down == null ||
                                      (event.localPosition - down).distance >
                                          8) {
                                    return;
                                  }
                                  final at = _notePoint(event.localPosition);
                                  if (at != null) {
                                    _editText(at.page, at.point, at.size);
                                  }
                                  return;
                                }
                                _notes.end();
                              },
                              onPointerCancel: (_) {
                                _textDown = null;
                                _notes.end();
                              },
                            ),
                          ),
                        ),
                      // A thumb on the side to drag through the file quickly
                      // (shows the page number).
                      PdfViewerScrollThumb(
                        controller: _viewer,
                        orientation: ScrollbarOrientation.left,
                        thumbSize: const Size(52, 30),
                        thumbBuilder: (context, thumbSize, pageNumber, _) =>
                            _ScrollThumb(pageNumber: pageNumber),
                      ),
                    ],
                  ),
                ),
                if (_pageCount > 0)
                  PositionedDirectional(
                    bottom: 16,
                    start: 16,
                    child: _PageBar(
                      page: _page,
                      count: _pageCount,
                      onTap: _goToPageDialog,
                      onPrevious: _page > 1
                          ? () => _viewer.goToPage(pageNumber: _page - 1)
                          : null,
                      onNext: _page < _pageCount
                          ? () => _viewer.goToPage(pageNumber: _page + 1)
                          : null,
                    ),
                  ),
                if (_drawing)
                  Positioned(
                    top: 12,
                    left: 0,
                    right: 0,
                    child: Center(
                      child: _NotesToolbar(
                        notes: _notes,
                        page: _page,
                        onDone: _toggleDrawing,
                      ),
                    ),
                  ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _Preparing extends StatelessWidget {
  const _Preparing();

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const SizedBox(
            width: 34,
            height: 34,
            child: CircularProgressIndicator(strokeWidth: 3),
          ),
          const SizedBox(height: 16),
          Text(
            'جارٍ تجهيز الملف…',
            style: GoogleFonts.cairo(fontSize: 16, fontWeight: FontWeight.w700),
          ),
        ],
      ),
    );
  }
}

class _Message extends StatelessWidget {
  const _Message({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 42, color: AppColors.greyDark),
            const SizedBox(height: 12),
            Text(text, textAlign: TextAlign.center, style: GoogleFonts.cairo()),
          ],
        ),
      ),
    );
  }
}

class _PageBar extends StatelessWidget {
  const _PageBar({
    required this.page,
    required this.count,
    required this.onTap,
    this.onPrevious,
    this.onNext,
  });

  final int page;
  final int count;
  final VoidCallback onTap;
  final VoidCallback? onPrevious;
  final VoidCallback? onNext;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Material(
      elevation: 3,
      color: scheme.surface,
      borderRadius: BorderRadius.circular(24),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            IconButton(
              tooltip: 'الصفحة السابقة',
              onPressed: onPrevious,
              icon: const Icon(Icons.chevron_right_rounded),
            ),
            InkWell(
              onTap: onTap,
              borderRadius: BorderRadius.circular(12),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                child: Text(
                  '$page / $count',
                  textDirection: TextDirection.ltr,
                  style: GoogleFonts.cairo(fontWeight: FontWeight.w700),
                ),
              ),
            ),
            IconButton(
              tooltip: 'الصفحة التالية',
              onPressed: onNext,
              icon: const Icon(Icons.chevron_left_rounded),
            ),
          ],
        ),
      ),
    );
  }
}

class _NotesToolbar extends StatelessWidget {
  const _NotesToolbar({
    required this.notes,
    required this.page,
    required this.onDone,
  });

  final PdfNotesController notes;
  final int page;
  final VoidCallback onDone;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return ListenableBuilder(
      listenable: notes,
      builder: (context, _) {
        final colors = notes.tool == NoteTool.highlighter
            ? PdfNotesController.highlightColors
            : PdfNotesController.penColors;
        Widget tool(NoteTool value, IconData icon, String tip) => IconButton(
          tooltip: tip,
          isSelected: notes.tool == value,
          onPressed: () => notes.selectTool(value),
          icon: Icon(icon),
          selectedIcon: Icon(icon, color: scheme.primary),
          style: IconButton.styleFrom(
            backgroundColor: notes.tool == value
                ? scheme.primary.withValues(alpha: 0.12)
                : null,
          ),
        );
        return Material(
          elevation: 4,
          color: scheme.surface,
          borderRadius: BorderRadius.circular(18),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  tool(NoteTool.pen, Icons.edit_rounded, 'قلم'),
                  tool(
                    NoteTool.highlighter,
                    Icons.border_color_rounded,
                    'تظليل',
                  ),
                  tool(NoteTool.text, Icons.text_fields_rounded, 'نص'),
                  tool(
                    NoteTool.eraser,
                    Icons.cleaning_services_rounded,
                    'ممحاة',
                  ),
                  const _Divider(),
                  if (notes.tool != NoteTool.eraser) ...[
                    for (final value in colors)
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 3),
                        child: InkWell(
                          onTap: () => notes.selectColor(value),
                          customBorder: const CircleBorder(),
                          child: Container(
                            width: 24,
                            height: 24,
                            decoration: BoxDecoration(
                              color: Color(value),
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: notes.color == value
                                    ? scheme.primary
                                    : scheme.outline,
                                width: notes.color == value ? 3 : 1,
                              ),
                            ),
                          ),
                        ),
                      ),
                    const _Divider(),
                    if (notes.tool == NoteTool.text)
                      for (final (index, size)
                          in PdfNotesController.textSizes.indexed)
                        IconButton(
                          tooltip: 'حجم النص',
                          onPressed: () => notes.selectTextSize(size),
                          icon: Text(
                            'أ',
                            style: GoogleFonts.cairo(
                              fontSize: 13.0 + index * 5,
                              fontWeight: FontWeight.w800,
                              height: 1.1,
                              color: notes.textSize == size
                                  ? scheme.primary
                                  : scheme.onSurface.withValues(alpha: 0.5),
                            ),
                          ),
                        ),
                    if (notes.tool != NoteTool.text)
                      for (final (width, size) in [
                        (0.0025, 6.0),
                        (0.004, 10.0),
                        (0.007, 14.0),
                      ])
                        IconButton(
                          tooltip: 'سماكة الخط',
                          onPressed: () => notes.selectWidth(width),
                          icon: Container(
                            width: size,
                            height: size,
                            decoration: BoxDecoration(
                              color: notes.penWidth == width
                                  ? scheme.primary
                                  : scheme.onSurface.withValues(alpha: 0.5),
                              shape: BoxShape.circle,
                            ),
                          ),
                        ),
                    const _Divider(),
                  ],
                  IconButton(
                    tooltip: 'تراجع',
                    onPressed: notes.canUndo ? notes.undo : null,
                    icon: const Icon(Icons.undo_rounded),
                  ),
                  IconButton(
                    tooltip: 'إعادة',
                    onPressed: notes.canRedo ? notes.redo : null,
                    icon: const Icon(Icons.redo_rounded),
                  ),
                  IconButton(
                    tooltip: 'مسح الصفحة',
                    onPressed: () => notes.clearPage(page),
                    icon: const Icon(Icons.delete_sweep_outlined),
                  ),
                  const _Divider(),
                  FilledButton(
                    onPressed: onDone,
                    style: FilledButton.styleFrom(
                      padding: const EdgeInsets.symmetric(horizontal: 14),
                    ),
                    child: Text(
                      'تم',
                      style: GoogleFonts.cairo(fontWeight: FontWeight.w700),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

class _Divider extends StatelessWidget {
  const _Divider();

  @override
  Widget build(BuildContext context) => Container(
    width: 1,
    height: 26,
    margin: const EdgeInsets.symmetric(horizontal: 6),
    color: Theme.of(context).colorScheme.outline,
  );
}

/// The reader's scroll thumb: a pill with the page number, dragged to move
/// through the file quickly.
class _ScrollThumb extends StatelessWidget {
  const _ScrollThumb({required this.pageNumber});

  final int? pageNumber;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return MouseRegion(
      cursor: SystemMouseCursors.grab,
      child: Container(
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: scheme.primary,
          borderRadius: BorderRadius.circular(15),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.25),
              blurRadius: 6,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Text(
          '${pageNumber ?? ''}',
          style: GoogleFonts.cairo(
            fontSize: 13,
            fontWeight: FontWeight.w800,
            color: scheme.onPrimary,
            height: 1.2,
          ),
        ),
      ),
    );
  }
}

/// Types a note's text: a new one, or edits / deletes ([initial] given) the
/// one under the click. Pops the text ('' = delete), or null to cancel.
class _TextNoteDialog extends StatefulWidget {
  const _TextNoteDialog({this.initial});

  final String? initial;

  @override
  State<_TextNoteDialog> createState() => _TextNoteDialogState();
}

class _TextNoteDialogState extends State<_TextNoteDialog> {
  late final _controller = TextEditingController(text: widget.initial ?? '')
    ..addListener(_followDirection);
  TextDirection _direction = TextDirection.rtl;

  /// Right to left for Arabic, left to right otherwise (English with
  /// punctuation showed reversed in a right-to-left box).
  void _followDirection() {
    final text = _controller.text.trim();
    final next = text.isEmpty || RegExp(r'[؀-ۿ]').hasMatch(text)
        ? TextDirection.rtl
        : TextDirection.ltr;
    if (next != _direction) setState(() => _direction = next);
  }

  @override
  void initState() {
    super.initState();
    _followDirection();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final editing = widget.initial != null;
    return Directionality(
      textDirection: TextDirection.rtl,
      child: AlertDialog(
        title: Text(
          editing ? 'تعديل النص' : 'إضافة نص',
          style: GoogleFonts.cairo(fontWeight: FontWeight.w700),
        ),
        content: SizedBox(
          width: 420,
          child: TextField(
            controller: _controller,
            autofocus: true,
            textDirection: _direction,
            minLines: 3,
            maxLines: 8,
            keyboardType: TextInputType.multiline,
            style: GoogleFonts.cairo(fontSize: 16),
            decoration: const InputDecoration(
              hintText: 'اكتب ملاحظتك هنا…',
              border: OutlineInputBorder(),
            ),
          ),
        ),
        actions: [
          if (editing)
            TextButton(
              onPressed: () => Navigator.pop(context, ''),
              style: TextButton.styleFrom(foregroundColor: AppColors.red),
              child: const Text('حذف'),
            ),
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('إلغاء'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, _controller.text),
            child: const Text('حفظ'),
          ),
        ],
      ),
    );
  }
}

/// A downloaded file that this device can no longer decrypt.
class UnreadableDownloadException implements Exception {
  const UnreadableDownloadException();
}

/// Whether [data] starts as a PDF does (`%PDF` within the first bytes, as
/// readers accept).
bool looksLikePdf(List<int> data) {
  const magic = [0x25, 0x50, 0x44, 0x46]; // %PDF
  final limit = data.length < 1024 ? data.length : 1024;
  for (var i = 0; i + magic.length <= limit; i++) {
    var match = true;
    for (var j = 0; j < magic.length; j++) {
      if (data[i + j] != magic[j]) {
        match = false;
        break;
      }
    }
    if (match) return true;
  }
  return false;
}
