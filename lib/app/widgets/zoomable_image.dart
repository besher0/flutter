import 'dart:io';
import 'dart:ui' show ImageFilter;

import 'package:coursaty_student_and_teacher/core/theme/app_colors.dart';
import 'package:coursaty_student_and_teacher/core/utils/extensions/build_context.dart';
import 'package:flutter/material.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'skeleton/skeleton.dart';

class ZoomableImage extends StatelessWidget {
  final String imageUrl;
  final double height;
  final double width;
  final BorderRadius borderRadius;
  final bool fromNetwork;

  /// The whole image in the box (no cropping), over a blurred copy of itself
  /// that fills the rest of the box. Off: the image covers the box (cropped
  /// to its shape), as before.
  final bool showWhole;

  const ZoomableImage({
    super.key,
    required this.imageUrl,
    this.height = 150,
    this.width = double.infinity,
    this.fromNetwork = true,
    this.showWhole = false,
    this.borderRadius = const BorderRadius.all(Radius.circular(12)),
  });

  Widget _network(BoxFit fit) => CachedNetworkImage(
    imageUrl: imageUrl,
    height: height,
    width: width,
    fit: fit,
    placeholder: (_, __) => ImageSkeleton(width: width, height: height),
    errorWidget: (_, __, ___) => const Icon(Icons.error),
  );

  @override
  Widget build(BuildContext context) {
    final tag = imageUrl; // unique hero tag
    return GestureDetector(
      onTap: () {
        Navigator.push(
          context,
          PageRouteBuilder(
            opaque: false,
            transitionDuration: const Duration(milliseconds: 300),
            reverseTransitionDuration: const Duration(milliseconds: 300),
            pageBuilder: (_, __, ___) => _FullScreenImage(
              imageUrl: imageUrl,
              tag: tag,
              fromNetwork: fromNetwork,
            ),
          ),
        );
      },
      child: MouseRegion(
        cursor: SystemMouseCursors.zoomIn,
        child: Hero(
          tag: tag,
          child: ClipRRect(
            borderRadius: borderRadius,
            child: !fromNetwork
                ? Container(
                    height: 200.h,
                    decoration: BoxDecoration(
                      border: Border.all(
                        color: AppColors.primaryLightTrackBorder,
                      ),
                      borderRadius: BorderRadius.circular(12),
                      image: DecorationImage(image: FileImage(File(imageUrl))),
                    ),
                  )
                : showWhole
                ? SizedBox(
                    height: height,
                    width: width,
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        // The same picture, blurred and dimmed, behind it:
                        // the box looks full whatever the image's shape.
                        ImageFiltered(
                          imageFilter: ImageFilter.blur(sigmaX: 24, sigmaY: 24),
                          child: _network(BoxFit.cover),
                        ),
                        ColoredBox(color: Colors.black.withValues(alpha: 0.12)),
                        _network(BoxFit.contain),
                      ],
                    ),
                  )
                : _network(BoxFit.cover),
          ),
        ),
      ),
    );
  }
}

/// An image on its own, over the page. It opens showing the whole image
/// (fitted to the screen); pinch, the mouse wheel or a double tap zoom in,
/// and zooming back out returns to the whole image. ⚠️ It used to be as wide
/// as the screen with `cover` and no height, so a tall picture (a teacher's
/// photo) ran past the screen and could not be zoomed out to be seen whole.
class _FullScreenImage extends StatefulWidget {
  final String imageUrl;
  final String tag;
  final bool fromNetwork;

  const _FullScreenImage({
    required this.imageUrl,
    required this.tag,
    this.fromNetwork = true,
  });

  @override
  State<_FullScreenImage> createState() => _FullScreenImageState();
}

class _FullScreenImageState extends State<_FullScreenImage> {
  final _zoom = TransformationController();
  TapDownDetails? _doubleTap;

  @override
  void dispose() {
    _zoom.dispose();
    super.dispose();
  }

  /// Double tap: 2.5× around the tapped point, or back to the whole image.
  void _toggleZoom() {
    if (_zoom.value.getMaxScaleOnAxis() > 1.01) {
      _zoom.value = Matrix4.identity();
      return;
    }
    final at = _doubleTap?.localPosition ?? Offset.zero;
    const scale = 2.5;
    _zoom.value = Matrix4.identity()
      ..translateByDouble(-at.dx * (scale - 1), -at.dy * (scale - 1), 0, 1)
      ..scaleByDouble(scale, scale, 1, 1);
  }

  @override
  Widget build(BuildContext context) {
    final image = widget.fromNetwork
        ? CachedNetworkImage(
            imageUrl: widget.imageUrl,
            fit: BoxFit.contain,
            placeholder: (_, __) => const Center(
              child: CircularProgressIndicator(color: Colors.white),
            ),
            errorWidget: (_, __, ___) =>
                const Icon(Icons.error, color: Colors.white),
          )
        : Image.file(File(widget.imageUrl), fit: BoxFit.contain);
    return Scaffold(
      backgroundColor: Colors.black.withValues(alpha: 0.92),
      body: Stack(
        children: [
          Positioned.fill(
            child: GestureDetector(
              onDoubleTapDown: (details) => _doubleTap = details,
              onDoubleTap: _toggleZoom,
              child: InteractiveViewer(
                transformationController: _zoom,
                minScale: 1,
                maxScale: 5,
                child: SafeArea(
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: Hero(
                      tag: widget.tag,
                      child: SizedBox.expand(child: image),
                    ),
                  ),
                ),
              ),
            ),
          ),
          SafeArea(
            child: Align(
              alignment: AlignmentDirectional.topStart,
              child: Padding(
                padding: const EdgeInsets.all(8),
                child: IconButton(
                  tooltip: 'إغلاق',
                  onPressed: () => context.pop(),
                  style: IconButton.styleFrom(
                    backgroundColor: Colors.black.withValues(alpha: 0.45),
                  ),
                  icon: const Icon(
                    Icons.close_rounded,
                    size: 28,
                    color: Colors.white,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
