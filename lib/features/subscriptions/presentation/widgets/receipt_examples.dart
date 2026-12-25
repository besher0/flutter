import 'dart:math' as math;

import 'package:coursaty_student_and_teacher/app/widgets/skeleton/skeleton.dart';
import 'package:coursaty_student_and_teacher/app/widgets/zoomable_image.dart';
import 'package:coursaty_student_and_teacher/core/platform/app_layout.dart';
import 'package:coursaty_student_and_teacher/features/subscriptions/data/sources/subscriptions_remote_datasource.dart';
import 'package:coursaty_student_and_teacher/features/subscriptions/presentation/screens/payment_qr_screen.dart'
    show PaymentImageDots;
import 'package:flutter/material.dart';
import 'package:get_it/get_it.dart';
import 'package:google_fonts/google_fonts.dart';

/// Loads the admin's example receipts (0 to 2 links).
typedef ReceiptExamplesLoader = Future<List<String>> Function();

Future<List<String>> _loadFromServer() =>
    GetIt.I<SubscriptionsRemoteDatasource>().getReceiptExamples();

/// «رفع إيصال الدفع»: example receipts the admin set (both optional), so the
/// student sees what to upload. Nothing at all when there is none, or when
/// they could not be loaded (the page works the same without them); a
/// shimmer card while loading.
class ReceiptExamplesSection extends StatefulWidget {
  const ReceiptExamplesSection({super.key, this.loader});

  /// Tests pass their own; the app asks `system-settings/payment-page`.
  final ReceiptExamplesLoader? loader;

  @override
  State<ReceiptExamplesSection> createState() => _ReceiptExamplesSectionState();
}

class _ReceiptExamplesSectionState extends State<ReceiptExamplesSection> {
  late final Future<List<String>> _examples = _load();

  Future<List<String>> _load() async {
    try {
      final urls = await (widget.loader ?? _loadFromServer)();
      return urls.take(2).toList();
    } catch (_) {
      return const [];
    }
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<List<String>>(
      future: _examples,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return const _ReceiptExamplesSkeleton();
        }
        final urls = snapshot.data ?? const [];
        if (urls.isEmpty) return const SizedBox.shrink();
        return ReceiptExamplesCard(urls: urls);
      },
    );
  }
}

/// The examples' height: a receipt is a tall phone screenshot.
double receiptExampleHeight() =>
    AppLayout.pick(phone: 360, tablet: 440, desktop: 440);

BoxDecoration _cardDecoration(ColorScheme colors) => BoxDecoration(
  color: colors.surface,
  borderRadius: BorderRadius.circular(18),
  border: Border.all(color: colors.primary.withValues(alpha: .16)),
  boxShadow: const [
    BoxShadow(color: Color(0x12000000), blurRadius: 12, offset: Offset(0, 3)),
  ],
);

/// The card: a title, then one example, or two side by side in a carousel
/// (swipe, or the dots) with the other one peeking at the edge.
class ReceiptExamplesCard extends StatelessWidget {
  const ReceiptExamplesCard({super.key, required this.urls});

  final List<String> urls;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final two = urls.length > 1;
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 10),
      decoration: _cardDecoration(colors),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: colors.primary.withValues(alpha: .12),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(
                  Icons.receipt_long_rounded,
                  color: colors.primary,
                  size: 22,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      two
                          ? 'أمثلة على الإيصال المطلوب'
                          : 'مثال على الإيصال المطلوب',
                      style: GoogleFonts.cairo(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    Text(
                      two
                          ? 'ارفع لقطة واضحة للإيصال مثل هذين المثالين.'
                          : 'ارفع لقطة واضحة للإيصال مثل هذا المثال.',
                      style: GoogleFonts.cairo(
                        fontSize: 12,
                        height: 1.5,
                        color: colors.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          ReceiptExampleGallery(urls: urls),
          const SizedBox(height: 4),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                Icons.zoom_in_rounded,
                size: 16,
                color: colors.onSurfaceVariant,
              ),
              const SizedBox(width: 4),
              Flexible(
                child: Text(
                  two
                      ? 'اسحب للتنقل بين المثالين، واضغط على الصورة لتكبيرها'
                      : 'اضغط على الصورة لتكبيرها',
                  textAlign: TextAlign.center,
                  style: GoogleFonts.cairo(
                    fontSize: 11.5,
                    color: colors.onSurfaceVariant,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// One example fills the card's width; two scroll in a [PageView] where the
/// one not shown is a little smaller and fainter, with dots under them.
class ReceiptExampleGallery extends StatefulWidget {
  const ReceiptExampleGallery({super.key, required this.urls});

  final List<String> urls;

  @override
  State<ReceiptExampleGallery> createState() => _ReceiptExampleGalleryState();
}

class _ReceiptExampleGalleryState extends State<ReceiptExampleGallery> {
  final PageController _pages = PageController(viewportFraction: 0.8);
  int _current = 0;

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  void _select(int index) => _pages.animateToPage(
    index,
    duration: const Duration(milliseconds: 300),
    curve: Curves.easeOut,
  );

  @override
  Widget build(BuildContext context) {
    final height = receiptExampleHeight();
    final urls = widget.urls;
    if (urls.length == 1) {
      return _ExampleImage(url: urls.first, height: height);
    }
    return Column(
      children: [
        SizedBox(
          height: height,
          child: HorizontalMouseDrag(
            child: PageView.builder(
              controller: _pages,
              itemCount: urls.length,
              onPageChanged: (index) => setState(() => _current = index),
              itemBuilder: (context, index) => AnimatedBuilder(
                animation: _pages,
                builder: (context, child) {
                  final page =
                      _pages.hasClients && _pages.position.haveDimensions
                      ? _pages.page ?? _current.toDouble()
                      : _current.toDouble();
                  final distance = math.min((page - index).abs(), 1.0);
                  return Opacity(
                    opacity: 1 - distance * 0.35,
                    child: Transform.scale(
                      scale: 1 - distance * 0.08,
                      child: child,
                    ),
                  );
                },
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 6),
                  child: _ExampleImage(
                    url: urls[index],
                    height: height,
                    label: 'مثال ${index + 1}',
                  ),
                ),
              ),
            ),
          ),
        ),
        PaymentImageDots(
          count: urls.length,
          current: _current,
          onSelect: _select,
        ),
      ],
    );
  }
}

/// The whole receipt over a blurred copy of itself; a tap opens it full
/// screen to zoom in ([ZoomableImage]).
class _ExampleImage extends StatelessWidget {
  const _ExampleImage({required this.url, required this.height, this.label});

  final String url;
  final double height;
  final String? label;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Stack(
      children: [
        DecoratedBox(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: colors.outline.withValues(alpha: .25)),
          ),
          child: ZoomableImage(
            imageUrl: url,
            height: height,
            showWhole: true,
            borderRadius: BorderRadius.circular(14),
          ),
        ),
        if (label != null)
          PositionedDirectional(
            top: 8,
            start: 8,
            child: IgnorePointer(
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 3,
                ),
                decoration: BoxDecoration(
                  color: Colors.black.withValues(alpha: .55),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  label!,
                  style: GoogleFonts.cairo(
                    color: Colors.white,
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

class _ReceiptExamplesSkeleton extends StatelessWidget {
  const _ReceiptExamplesSkeleton();

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return AppShimmer(
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: _cardDecoration(colors),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                ImageSkeleton(
                  width: 38,
                  height: 38,
                  borderRadius: BorderRadius.circular(12),
                ),
                const SizedBox(width: 10),
                const Expanded(child: SkeletonText(fontSize: 15, lines: 2)),
              ],
            ),
            const SizedBox(height: 12),
            ImageSkeleton(
              width: double.infinity,
              height: receiptExampleHeight(),
              borderRadius: BorderRadius.circular(14),
            ),
          ],
        ),
      ),
    );
  }
}
