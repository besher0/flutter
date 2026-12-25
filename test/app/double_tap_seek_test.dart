// ignore_for_file: implementation_imports
import 'package:better_player_plus/src/controls/better_player_multiple_gesture_detector.dart';
import 'package:coursaty_student_and_teacher/app/widgets/double_tap_seek.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// Stands in for better_player's controls: like them, it owns the player's
/// double tap and passes it up through [BetterPlayerMultipleGestureDetector].
class _FakeControls extends StatelessWidget {
  const _FakeControls();

  @override
  Widget build(BuildContext context) => GestureDetector(
    behavior: HitTestBehavior.opaque,
    onTap: () {},
    onDoubleTap: () =>
        BetterPlayerMultipleGestureDetector.of(context)?.onDoubleTap?.call(),
  );
}

void main() {
  late Duration position;
  late List<Duration> seeks;

  setUp(() {
    position = const Duration(seconds: 60);
    seeks = [];
  });

  Future<void> pumpLayer(
    WidgetTester tester, {
    Duration duration = const Duration(minutes: 5),
    TextDirection direction = TextDirection.rtl,
  }) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Directionality(
          textDirection: direction,
          child: Center(
            child: SizedBox(
              width: 400,
              height: 225,
              child: DoubleTapSeekLayer(
                position: () => position,
                duration: () => duration,
                seekTo: (target) {
                  seeks.add(target);
                  position = target;
                },
                child: const _FakeControls(),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Future<void> doubleTapAt(WidgetTester tester, Offset at) async {
    await tester.tapAt(at);
    await tester.pump(const Duration(milliseconds: 80));
    await tester.tapAt(at);
    await tester.pump(const Duration(milliseconds: 50));
  }

  /// The bubble showing now (both sides are built; the hidden one is clear).
  Finder shownBubble(Finder content) => find.ancestor(
    of: content,
    matching: find.byWidgetPredicate(
      (w) => w is AnimatedOpacity && w.opacity == 1,
    ),
  );

  Offset side(WidgetTester tester, {required bool right}) {
    final box = tester.getRect(find.byType(DoubleTapSeekLayer));
    return Offset(right ? box.right - 40 : box.left + 40, box.center.dy);
  }

  testWidgets('double tap on the right half seeks 10 s forward', (
    tester,
  ) async {
    await pumpLayer(tester);
    await doubleTapAt(tester, side(tester, right: true));
    expect(seeks, [const Duration(seconds: 70)]);
    expect(shownBubble(find.text('10 ثوانٍ')), findsOneWidget);
    expect(
      shownBubble(find.byIcon(Icons.fast_forward_rounded)),
      findsOneWidget,
    );
    expect(shownBubble(find.byIcon(Icons.fast_rewind_rounded)), findsNothing);
    await tester.pump(const Duration(seconds: 1));
  });

  testWidgets('double tap on the left half seeks 10 s back (RTL or LTR)', (
    tester,
  ) async {
    for (final direction in TextDirection.values) {
      position = const Duration(seconds: 60);
      seeks = [];
      await pumpLayer(tester, direction: direction);
      await doubleTapAt(tester, side(tester, right: false));
      expect(seeks, [const Duration(seconds: 50)], reason: '$direction');
      await tester.pump(const Duration(seconds: 1));
    }
  });

  testWidgets('a single tap does not seek', (tester) async {
    await pumpLayer(tester);
    await tester.tapAt(side(tester, right: true));
    await tester.pump(const Duration(seconds: 1));
    expect(seeks, isEmpty);
  });

  testWidgets('quick double taps add up, shown in the bubble', (tester) async {
    await pumpLayer(tester);
    await doubleTapAt(tester, side(tester, right: true));
    await tester.pump(const Duration(milliseconds: 150));
    await doubleTapAt(tester, side(tester, right: true));
    expect(seeks.last, const Duration(seconds: 80));
    expect(shownBubble(find.text('20 ثانية')), findsOneWidget);
    await tester.pump(const Duration(seconds: 1));
  });

  testWidgets('stays inside the video', (tester) async {
    position = const Duration(seconds: 4);
    await pumpLayer(tester, duration: const Duration(seconds: 100));
    await doubleTapAt(tester, side(tester, right: false));
    expect(seeks.last, Duration.zero);
    await tester.pump(const Duration(seconds: 1));

    position = const Duration(seconds: 95);
    await doubleTapAt(tester, side(tester, right: true));
    expect(seeks.last, const Duration(seconds: 100));
    await tester.pump(const Duration(seconds: 1));
  });

  testWidgets('does nothing before the video has a duration', (tester) async {
    await pumpLayer(tester, duration: Duration.zero);
    await doubleTapAt(tester, side(tester, right: true));
    expect(seeks, isEmpty);
    await tester.pump(const Duration(seconds: 1));
  });

  test('seconds label', () {
    expect(seekSecondsLabel(10), '10 ثوانٍ');
    expect(seekSecondsLabel(20), '20 ثانية');
  });
}
