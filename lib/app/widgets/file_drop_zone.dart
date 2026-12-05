import 'dart:async';
import 'dart:io';
import 'dart:math' as math;

import 'package:image_picker/image_picker.dart' show XFile;
import 'package:desktop_drop/desktop_drop.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../core/common/helper/helper_functions.dart';
import '../../core/theme/app_colors.dart';

/// What a [FileDropZone] accepts.
enum DropFileKind {
  video(
    noun: 'الفيديو',
    extensions: {
      'mp4', 'mov', 'm4v', 'mkv', 'avi', 'webm', 'wmv', 'mpeg', 'mpg', '3gp', //
    },
    icon: Icons.movie_creation_outlined,
  ),
  pdf(noun: 'الملف', extensions: {'pdf'}, icon: Icons.picture_as_pdf_outlined);

  const DropFileKind({
    required this.noun,
    required this.extensions,
    required this.icon,
  });

  final String noun;
  final Set<String> extensions;
  final IconData icon;

  /// Shown under the zone: «PDF فقط» or the common video formats.
  String get formatsHint =>
      this == pdf ? 'ملفات PDF فقط' : 'MP4 · MOV · MKV · AVI · WEBM وغيرها';

  bool accepts(String path) {
    final dot = path.lastIndexOf('.');
    if (dot < 0 || dot == path.length - 1) return false;
    return extensions.contains(path.substring(dot + 1).toLowerCase());
  }
}

/// Why a drop was refused, or null when [paths] is one file of [kind].
@visibleForTesting
String? dropRejection(DropFileKind kind, List<String> paths) {
  if (paths.isEmpty) return null;
  if (paths.length > 1) return 'اسحب ${kind.noun} واحداً فقط';
  final path = paths.single;
  if (FileSystemEntity.isDirectorySync(path)) {
    return 'هذا مجلد، اسحب ${kind.noun} نفسه';
  }
  if (!kind.accepts(path)) {
    return kind == DropFileKind.pdf
        ? 'يُقبل ملف PDF فقط'
        : 'هذا ليس فيديو، اسحب ملف فيديو مثل MP4 أو MOV';
  }
  final file = File(path);
  if (!file.existsSync() || file.lengthSync() == 0) {
    return 'تعذرت قراءة ${kind.noun}، جرّب ملفاً آخر';
  }
  return null;
}

/// Desktop: a file is dropped onto the zone from the Windows explorer, or
/// chosen with the button inside it (the phone's picker, unchanged).
///
/// Only one file of [kind] is accepted; anything else is refused with a
/// reason. The zone only listens while its page is the current route, so a
/// dialog or a page on top does not receive the drop.
class FileDropZone extends StatefulWidget {
  const FileDropZone({
    super.key,
    required this.kind,
    required this.file,
    required this.onFile,
    required this.onPick,
    this.onClear,
    this.picking = false,
    this.lockedReason,
  });

  final DropFileKind kind;

  /// The chosen file, shown as a tile; null shows the empty zone.
  final XFile? file;
  final ValueChanged<XFile> onFile;

  /// Opens the system picker (the old button).
  final VoidCallback onPick;
  final VoidCallback? onClear;

  /// The picker is copying the chosen file.
  final bool picking;

  /// The file cannot change now (an upload is running); shown instead.
  final String? lockedReason;

  @override
  State<FileDropZone> createState() => _FileDropZoneState();
}

class _FileDropZoneState extends State<FileDropZone> {
  bool _hovering = false;
  String? _error;
  Timer? _errorTimer;

  bool get _locked => widget.lockedReason != null || widget.picking;

  void _onDrop(DropDoneDetails details) {
    setState(() => _hovering = false);
    if (_locked) return;
    final paths = [for (final item in details.files) item.path];
    final rejection = dropRejection(widget.kind, paths);
    if (rejection != null) {
      _showError(rejection);
      return;
    }
    if (paths.isEmpty) return;
    _clearError();
    widget.onFile(XFile(paths.single));
  }

  void _showError(String message) {
    _errorTimer?.cancel();
    setState(() => _error = message);
    _errorTimer = Timer(const Duration(seconds: 4), _clearError);
  }

  void _clearError() {
    _errorTimer?.cancel();
    if (mounted && _error != null) setState(() => _error = null);
  }

  @override
  void dispose() {
    _errorTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final isCurrent = ModalRoute.of(context)?.isCurrent ?? true;
    final active = _hovering && !_locked;
    final accent = _error != null
        ? scheme.error
        : active
        ? scheme.primary
        : scheme.primary.withValues(alpha: 0.45);

    return DropTarget(
      enable: isCurrent,
      onDragEntered: (_) => setState(() => _hovering = true),
      onDragExited: (_) => setState(() => _hovering = false),
      onDragDone: _onDrop,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        curve: Curves.easeOut,
        decoration: BoxDecoration(
          color: _error != null
              ? scheme.error.withValues(alpha: 0.06)
              : scheme.primary.withValues(alpha: active ? 0.10 : 0.035),
          borderRadius: BorderRadius.circular(16),
        ),
        child: CustomPaint(
          painter: _DashedBorderPainter(
            color: accent,
            strokeWidth: active ? 2 : 1.4,
            radius: 16,
            dashed: !active,
          ),
          child: AnimatedSize(
            duration: const Duration(milliseconds: 200),
            alignment: Alignment.topCenter,
            child: widget.file == null
                ? _empty(context, active)
                : Stack(
                    children: [
                      _chosen(context),
                      if (active)
                        Positioned.fill(child: _replaceOverlay(context)),
                    ],
                  ),
          ),
        ),
      ),
    );
  }

  Widget _empty(BuildContext context, bool active) {
    final scheme = Theme.of(context).colorScheme;
    final noun = widget.kind.noun;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 28),
      child: Column(
        children: [
          AnimatedScale(
            scale: active ? 1.12 : 1,
            duration: const Duration(milliseconds: 180),
            child: Container(
              width: 64,
              height: 64,
              decoration: BoxDecoration(
                color: (_error != null ? scheme.error : scheme.primary)
                    .withValues(alpha: 0.12),
                shape: BoxShape.circle,
              ),
              child: Icon(
                _error != null
                    ? Icons.error_outline_rounded
                    : active
                    ? Icons.file_download_outlined
                    : Icons.cloud_upload_outlined,
                size: 30,
                color: _error != null ? scheme.error : scheme.primary,
              ),
            ),
          ),
          const SizedBox(height: 14),
          Text(
            active ? 'أفلت $noun هنا' : 'اسحب $noun وأفلته هنا',
            textAlign: TextAlign.center,
            style: GoogleFonts.cairo(
              fontSize: 16,
              fontWeight: FontWeight.w700,
              color: scheme.onSurface,
            ),
          ),
          if (_error != null) ...[
            const SizedBox(height: 4),
            Text(
              _error!,
              textAlign: TextAlign.center,
              style: GoogleFonts.cairo(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: scheme.error,
              ),
            ),
          ],
          // Faded, not removed, while a file hovers: the zone keeps its size,
          // so nothing below it moves under the cursor.
          IgnorePointer(
            ignoring: active,
            child: AnimatedOpacity(
              opacity: active ? 0 : 1,
              duration: const Duration(milliseconds: 150),
              child: Column(
                children: [
                  const SizedBox(height: 12),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const _OrLine(),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 10),
                        child: Text(
                          'أو',
                          style: GoogleFonts.cairo(
                            fontSize: 13,
                            color: AppColors.greyDark,
                          ),
                        ),
                      ),
                      const _OrLine(),
                    ],
                  ),
                  const SizedBox(height: 12),
                  _pickButton(context),
                  const SizedBox(height: 12),
                  Text(
                    widget.kind.formatsHint,
                    style: GoogleFonts.cairo(
                      fontSize: 12,
                      color: AppColors.greyDark,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _replaceOverlay(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: Color.alphaBlend(
          scheme.primary.withValues(alpha: 0.10),
          scheme.surface,
        ).withValues(alpha: 0.94),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Center(
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.swap_horiz_rounded, color: scheme.primary),
            const SizedBox(width: 8),
            Text(
              'أفلت ${widget.kind.noun} لاستبداله',
              style: GoogleFonts.cairo(
                fontSize: 15,
                fontWeight: FontWeight.w700,
                color: scheme.primary,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _pickButton(BuildContext context, {bool compact = false}) {
    final scheme = Theme.of(context).colorScheme;
    if (widget.picking) {
      return Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const SizedBox(
            width: 16,
            height: 16,
            child: CircularProgressIndicator(strokeWidth: 2),
          ),
          const SizedBox(width: 8),
          Text(
            'جارٍ تجهيز ${widget.kind.noun}…',
            style: GoogleFonts.cairo(fontSize: 14),
          ),
        ],
      );
    }
    final label = compact ? 'تغيير' : 'اختيار ${widget.kind.noun} من الجهاز';
    return OutlinedButton.icon(
      onPressed: _locked ? null : widget.onPick,
      icon: Icon(
        compact ? Icons.swap_horiz_rounded : Icons.folder_open_rounded,
        size: 18,
      ),
      label: Text(
        label,
        style: GoogleFonts.cairo(fontSize: 14, fontWeight: FontWeight.w600),
      ),
      style: OutlinedButton.styleFrom(
        foregroundColor: scheme.primary,
        side: BorderSide(color: scheme.primary.withValues(alpha: 0.5)),
        padding: EdgeInsets.symmetric(
          horizontal: compact ? 12 : 18,
          vertical: compact ? 8 : 12,
        ),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      ),
    );
  }

  Widget _chosen(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final file = widget.file!;
    return Padding(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: scheme.primary.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(widget.kind.icon, color: scheme.primary),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // The name without its extension (the format is shown
                    // beside the size): «lecture 1.mp4» inside Arabic text
                    // would otherwise be split by the text direction.
                    Text(
                      _baseName(file),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: GoogleFonts.cairo(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: scheme.onSurface,
                      ),
                    ),
                    _FileSize(path: file.path, format: _extension(file)),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              if (widget.lockedReason == null) ...[
                _pickButton(context, compact: true),
                if (widget.onClear != null && !widget.picking)
                  IconButton(
                    tooltip: 'إزالة',
                    onPressed: () {
                      _clearError();
                      widget.onClear!();
                    },
                    icon: Icon(Icons.close_rounded, color: scheme.error),
                  ),
              ],
            ],
          ),
          const SizedBox(height: 8),
          Text(
            widget.lockedReason ??
                (_error ?? 'يمكنك سحب ${widget.kind.noun} آخر هنا لاستبداله'),
            style: GoogleFonts.cairo(
              fontSize: 12,
              color: _error != null ? scheme.error : AppColors.greyDark,
            ),
          ),
        ],
      ),
    );
  }
}

/// The file's own name (an XFile's `name` keeps folders after a `/` on
/// Windows).
String _fileName(XFile file) {
  final path = file.path.isEmpty ? file.name : file.path;
  return path.split(RegExp(r'[\\/]')).last;
}

String _baseName(XFile file) {
  final name = _fileName(file);
  final dot = name.lastIndexOf('.');
  return dot > 0 ? name.substring(0, dot) : name;
}

/// «MP4», «PDF»; empty without an extension.
String _extension(XFile file) {
  final name = _fileName(file);
  final dot = name.lastIndexOf('.');
  return dot > 0 && dot < name.length - 1
      ? name.substring(dot + 1).toUpperCase()
      : '';
}

class _FileSize extends StatelessWidget {
  const _FileSize({required this.path, required this.format});

  final String path;
  final String format;

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<int>(
      key: ValueKey(path),
      future: File(path).length(),
      builder: (context, snapshot) {
        final bytes = snapshot.data;
        final size = bytes == null
            ? null
            : HelperFunctions.getSizeFromBytes(bytes);
        return Text(
          [if (format.isNotEmpty) format, ?size].join(' · '),
          style: GoogleFonts.cairo(fontSize: 12, color: AppColors.greyDark),
        );
      },
    );
  }
}

class _OrLine extends StatelessWidget {
  const _OrLine();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 48,
      height: 1,
      color: Theme.of(context).colorScheme.outline,
    );
  }
}

/// A rounded border, dashed while idle and solid while a file hovers.
class _DashedBorderPainter extends CustomPainter {
  _DashedBorderPainter({
    required this.color,
    required this.strokeWidth,
    required this.radius,
    required this.dashed,
  });

  final Color color;
  final double strokeWidth;
  final double radius;
  final bool dashed;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = strokeWidth
      ..style = PaintingStyle.stroke;
    final inset = strokeWidth / 2;
    final rrect = RRect.fromRectAndRadius(
      Rect.fromLTWH(
        inset,
        inset,
        size.width - strokeWidth,
        size.height - strokeWidth,
      ),
      Radius.circular(radius),
    );
    final path = Path()..addRRect(rrect);
    if (!dashed) {
      canvas.drawPath(path, paint);
      return;
    }
    const dash = 8.0, gap = 6.0;
    for (final metric in path.computeMetrics()) {
      var distance = 0.0;
      while (distance < metric.length) {
        final end = math.min(distance + dash, metric.length);
        canvas.drawPath(metric.extractPath(distance, end), paint);
        distance += dash + gap;
      }
    }
  }

  @override
  bool shouldRepaint(_DashedBorderPainter old) =>
      old.color != color ||
      old.strokeWidth != strokeWidth ||
      old.dashed != dashed ||
      old.radius != radius;
}
