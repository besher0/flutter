import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../../core/common/constant/design/app_assets.dart';
import '../../../../core/platform/app_layout.dart';
import '../../../../core/theme/app_colors.dart';

/// The sign-in and sign-up pages' frame. Phones: the form as before (in a
/// [SafeArea]); tablets: the same form centred at a readable width. Desktop:
/// a brand panel beside the form, which sits in a card of a readable width
/// instead of stretching across the window.
class DesktopAuthLayout extends StatelessWidget {
  const DesktopAuthLayout({
    super.key,
    required this.child,
    this.expand = false,
    this.maxWidth = 460,
  });

  final Widget child;

  /// The card takes the window's height (a form with its own scrolling
  /// steps, as sign-up); otherwise it is as tall as the form and centred.
  final bool expand;
  final double maxWidth;

  @override
  Widget build(BuildContext context) {
    // Tablet: the phone's form, at a readable width in the middle.
    if (AppLayout.isTablet) {
      return SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: BoxConstraints(maxWidth: maxWidth + 60),
            child: child,
          ),
        ),
      );
    }
    if (!AppLayout.isDesktopLayout) return SafeArea(child: child);
    final scheme = Theme.of(context).colorScheme;
    return Row(
      children: [
        const Expanded(flex: 5, child: _BrandPanel()),
        Expanded(
          flex: 6,
          child: ColoredBox(
            color: Color.alphaBlend(
              scheme.primary.withValues(alpha: 0.03),
              scheme.surface,
            ),
            child: Align(
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  maxWidth: maxWidth,
                  minHeight: expand ? double.infinity : 0,
                ),
                child: Card(
                  elevation: 0,
                  margin: const EdgeInsets.all(24),
                  color: scheme.surface,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(20),
                    side: BorderSide(
                      color: scheme.primary.withValues(alpha: 0.10),
                    ),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    child: child,
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _BrandPanel extends StatelessWidget {
  const _BrandPanel();

  static const _features = [
    (Icons.menu_book_rounded, 'كورسات جامعتك وملفاتها وأتمتاتها في مكان واحد'),
    (Icons.lock_rounded, 'ملفاتك المحمّلة مشفّرة وتفتح من دون إنترنت'),
    (Icons.draw_rounded, 'اكتب ولوّن على ملفاتك وتُحفظ ملاحظاتك معها'),
    (
      Icons.cast_for_education_rounded,
      'وللأساتذة: أدِر كورساتك ودروسك وإيراداتك من حاسوبك',
    ),
  ];

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: AlignmentDirectional.topStart,
          end: AlignmentDirectional.bottomEnd,
          colors: [AppColors.primary, AppColors.primaryDarker],
        ),
      ),
      child: Stack(
        children: [
          // Soft circles for depth.
          PositionedDirectional(
            top: -80,
            end: -60,
            child: _Glow(size: 260, opacity: 0.08),
          ),
          PositionedDirectional(
            bottom: -110,
            start: -70,
            child: _Glow(size: 320, opacity: 0.06),
          ),
          Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(40),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 420),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(22),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.18),
                            blurRadius: 24,
                            offset: const Offset(0, 8),
                          ),
                        ],
                      ),
                      child: Image.asset(
                        AppAssets.logo,
                        height: 72,
                        cacheHeight: 216,
                      ),
                    ),
                    const SizedBox(height: 28),
                    Text(
                      'كورساتي على حاسوبك',
                      style: GoogleFonts.cairo(
                        fontSize: 30,
                        fontWeight: FontWeight.w800,
                        color: Colors.white,
                        height: 1.3,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'دراستك الجامعية في نافذة واحدة، للطلاب والأساتذة',
                      style: GoogleFonts.cairo(
                        fontSize: 16,
                        color: Colors.white.withValues(alpha: 0.82),
                      ),
                    ),
                    const SizedBox(height: 32),
                    for (final (icon, text) in _features)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 14),
                        child: Row(
                          children: [
                            Container(
                              width: 38,
                              height: 38,
                              decoration: BoxDecoration(
                                color: Colors.white.withValues(alpha: 0.12),
                                borderRadius: BorderRadius.circular(11),
                              ),
                              child: Icon(icon, color: Colors.white, size: 20),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Text(
                                text,
                                style: GoogleFonts.cairo(
                                  fontSize: 15,
                                  fontWeight: FontWeight.w600,
                                  color: Colors.white,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Glow extends StatelessWidget {
  const _Glow({required this.size, required this.opacity});

  final double size;
  final double opacity;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: Colors.white.withValues(alpha: opacity),
      ),
    );
  }
}
