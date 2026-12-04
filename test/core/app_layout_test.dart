import 'package:coursaty_student_and_teacher/core/common/constant/design/constant_design.dart';
import 'package:coursaty_student_and_teacher/core/platform/app_layout.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// Runs [body] as [platform] on a screen of [screen] logical pixels.
void _on(TargetPlatform platform, Size screen, void Function() body) {
  debugDefaultTargetPlatformOverride = platform;
  AppLayout.screenChanged(screen);
  try {
    body();
  } finally {
    debugDefaultTargetPlatformOverride = null;
    AppLayout.screenChanged(Size.zero);
  }
}

void main() {
  test('a phone keeps the 375 design, scaled to its screen', () {
    _on(TargetPlatform.android, const Size(412, 915), () {
      expect(AppLayout.isTablet, isFalse);
      expect(AppLayout.isLargeScreen, isFalse);
      expect(AppLayout.designSizeFor(const Size(412, 915)), kDesignSize);
      expect(AppLayout.pick(phone: 1, tablet: 2, desktop: 3), 1);
    });
    // A phone on its side is still a phone.
    _on(TargetPlatform.iOS, const Size(844, 390), () {
      expect(AppLayout.isTablet, isFalse);
    });
  });

  test('a tablet is drawn at its real size, upright or on its side', () {
    for (final screen in const [Size(800, 1280), Size(1280, 800)]) {
      _on(TargetPlatform.android, screen, () {
        expect(AppLayout.isTablet, isTrue);
        expect(AppLayout.isLargeScreen, isTrue);
        expect(AppLayout.isDesktopLayout, isFalse);
        // Its own size as the design size: ScreenUtil then scales 1:1 (the
        // 375 design stretched to 800 made everything 2.1 times too large).
        expect(AppLayout.designSizeFor(screen), screen);
        expect(AppLayout.pick(phone: 1, tablet: 2, desktop: 3), 2);
        expect(AppLayout.pick(phone: 1, desktop: 3), 3);
      });
    }
    // The 600 dp line: a 7-inch tablet is one, a large phone is not.
    _on(TargetPlatform.android, const Size(600, 960), () {
      expect(AppLayout.isTablet, isTrue);
    });
    _on(TargetPlatform.android, const Size(599, 960), () {
      expect(AppLayout.isTablet, isFalse);
    });
  });

  test('a desktop window is not a tablet and is capped at the frame', () {
    _on(TargetPlatform.windows, const Size(2560, 1300), () {
      expect(AppLayout.isTablet, isFalse);
      expect(AppLayout.isDesktopLayout, isTrue);
      expect(
        AppLayout.designSizeFor(const Size(2560, 1300)),
        const Size(AppLayout.maxContentWidth, 1300),
      );
      expect(AppLayout.pick(phone: 1, tablet: 2, desktop: 3), 3);
    });
  });

  testWidgets('wide content on tablets and desktop, the sidebar on desktop', (
    tester,
  ) async {
    Future<(bool wide, bool sidebar)> at(
      TargetPlatform platform,
      Size screen,
    ) async {
      debugDefaultTargetPlatformOverride = platform;
      AppLayout.screenChanged(screen);
      late (bool, bool) result;
      await tester.pumpWidget(
        MediaQuery(
          data: MediaQueryData(size: screen),
          child: Builder(
            builder: (context) {
              result = (
                AppLayout.isWide(context),
                AppLayout.hasSidebar(context),
              );
              return const SizedBox();
            },
          ),
        ),
      );
      debugDefaultTargetPlatformOverride = null;
      AppLayout.screenChanged(Size.zero);
      return result;
    }

    expect(await at(TargetPlatform.android, const Size(412, 915)), (
      false,
      false,
    ));
    // A tablet: grids and columns, but the phone's bottom bar.
    expect(await at(TargetPlatform.android, const Size(800, 1280)), (
      true,
      false,
    ));
    expect(await at(TargetPlatform.iOS, const Size(1180, 820)), (true, false));
    expect(await at(TargetPlatform.windows, const Size(1366, 768)), (
      true,
      true,
    ));
  });
}
