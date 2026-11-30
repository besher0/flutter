import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';

import 'app_platform.dart';

/// Layout rules shared by the phone and desktop versions.
///
/// The screens are designed for a phone. On a desktop window they keep that
/// design but at their real size (ScreenUtil scales 1:1 there, see
/// `CoursatyApp`), inside a content area of at most [maxContentWidth], and
/// pages with more room ([isWide]) can lay out side by side.
abstract final class AppLayout {
  /// Widest the app grows; wider windows centre it. A full-HD screen is
  /// filled (the old 1280 left wide empty bands on both sides); only bigger
  /// monitors get side margins.
  static const double maxContentWidth = 1920;

  /// From this width a desktop window gets the desktop layouts (side
  /// navigation, two columns).
  static const double wideBreakpoint = 900;

  /// Smallest window the desktop app allows (also set in the Windows runner).
  static const Size minWindowSize = Size(1024, 680);

  /// The area the app is drawn in inside a desktop window of [window] size.
  static Size contentSize(Size window) => Size(
    window.width > maxContentWidth ? maxContentWidth : window.width,
    window.height,
  );

  /// Course cards: 80% of the phone's width; a fixed width on desktop, where
  /// 80% of the window made one card fill the row.
  static double get courseCardWidth => AppPlatform.isDesktop ? 340 : 0.8.sw;

  /// Cards shown in a horizontal list (notifications, points of sale).
  static double listCardWidth(double phoneWidth) =>
      AppPlatform.isDesktop ? 420 : phoneWidth;

  static bool isWide(BuildContext context) =>
      AppPlatform.isDesktop &&
      MediaQuery.sizeOf(context).width >= wideBreakpoint;
}

/// App-wide scrolling: Flutter's default (on desktop the mouse wheel scrolls,
/// the mouse does not drag).
///
/// ⚠️ Mouse drag used to be on for every list. Inside a scrolling page the
/// list's drag handling then swallowed clicks on the desktop video controls
/// (play/pause did nothing on the "add video" page). Only horizontal rows
/// get mouse drag ([HorizontalDragScrollBehavior]), since a plain wheel does
/// not scroll them (it needs Shift): wrap them in [HorizontalMouseDrag].
class AppScrollBehavior extends MaterialScrollBehavior {
  const AppScrollBehavior();
}

/// Mouse drag for one horizontal list on desktop (see [HorizontalMouseDrag]).
class HorizontalDragScrollBehavior extends MaterialScrollBehavior {
  const HorizontalDragScrollBehavior();

  @override
  Set<PointerDeviceKind> get dragDevices => {
    ...super.dragDevices,
    if (AppPlatform.isDesktop) PointerDeviceKind.mouse,
  };
}

/// Wrap a horizontal list so the mouse can drag it on desktop. Phones are
/// unchanged.
class HorizontalMouseDrag extends StatelessWidget {
  const HorizontalMouseDrag({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (!AppPlatform.isDesktop) return child;
    return ScrollConfiguration(
      behavior: const HorizontalDragScrollBehavior(),
      child: child,
    );
  }
}

/// Forms (add course, lecture, video, file, question, notification, profile)
/// keep a readable width on desktop instead of stretching across the window:
/// the form is a card on a softly tinted page, so the room beside it reads as
/// background rather than empty white. Phones get the child unchanged.
class DesktopFormWidth extends StatelessWidget {
  const DesktopFormWidth({super.key, required this.child});

  static const double maxWidth = 820;

  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (!AppPlatform.isDesktop) return child;
    final scheme = Theme.of(context).colorScheme;
    return ColoredBox(
      color: Color.alphaBlend(
        scheme.primary.withValues(alpha: 0.04),
        scheme.surface,
      ),
      child: Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: maxWidth),
          child: Container(
            margin: const EdgeInsets.fromLTRB(20, 16, 20, 16),
            clipBehavior: Clip.antiAlias,
            decoration: BoxDecoration(
              color: scheme.surface,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: scheme.primary.withValues(alpha: 0.08)),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.04),
                  blurRadius: 18,
                  offset: const Offset(0, 6),
                ),
              ],
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              child: child,
            ),
          ),
        ),
      ),
    );
  }
}

/// Centres the whole app inside [AppLayout.maxContentWidth] on desktop.
/// Phones get the child unchanged.
class DesktopFrame extends StatelessWidget {
  const DesktopFrame({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (!AppPlatform.isDesktop) return child;
    final scheme = Theme.of(context).colorScheme;
    return ColoredBox(
      // Only seen on monitors wider than the frame: a tinted backdrop with the
      // app as a card on it, instead of white bands.
      color: Color.alphaBlend(
        scheme.primary.withValues(alpha: 0.06),
        scheme.surface,
      ),
      child: Center(
        child: Container(
          constraints: const BoxConstraints(
            maxWidth: AppLayout.maxContentWidth,
          ),
          decoration: BoxDecoration(
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.06),
                blurRadius: 24,
              ),
            ],
          ),
          child: child,
        ),
      ),
    );
  }
}

/// Marks a page shown as a section of the desktop shell (beside the
/// sidebar) instead of pushed on its own: its app bar shows no back arrow,
/// since there is nothing to go back to.
class EmbeddedInDesktopShell extends InheritedWidget {
  const EmbeddedInDesktopShell({super.key, required super.child});

  static bool of(BuildContext context) =>
      context.getInheritedWidgetOfExactType<EmbeddedInDesktopShell>() != null;

  @override
  bool updateShouldNotify(EmbeddedInDesktopShell oldWidget) => false;
}

/// A page whose desktop sidebar the user may hide (to a thin strip) and
/// bring back, e.g. the file reader, which wants the whole width. Pages
/// pushed with `context.pushPage` that implement it get the hide button.
abstract interface class CollapsibleDesktopSidebar {}
