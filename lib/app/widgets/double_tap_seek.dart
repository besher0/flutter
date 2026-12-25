import 'dart:async';
import 'dart:math' as math;

// ignore: implementation_imports
import 'package:better_player_plus/src/controls/better_player_multiple_gesture_detector.dart';
import 'package:better_player_plus/better_player_plus.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

/// Phone players: a double tap on the right half of the video moves 10 s
/// forward, on the left half 10 s back (the screen's sides, whatever the
/// language direction). Replaces the ±10 s buttons, which are turned off
/// (`enableSkips: false`).
///
/// better_player's controls (our material copy on Android, the package's
/// cupertino ones on iOS) already own the player's double tap and pass it up
/// through [BetterPlayerMultipleGestureDetector]; this layer provides that
/// callback and takes the side from where the finger touched (a [Listener],
/// which sees the touch without taking part in the gesture). Quick repeated
/// double taps add up (20 s, 30 s…), shown in a bubble on that side.
class DoubleTapSeekLayer extends StatefulWidget {
  const DoubleTapSeekLayer({
    super.key,
    required this.position,
    required this.duration,
    required this.seekTo,
    required this.child,
    this.step = const Duration(seconds: 10),
  });

  /// For a better_player player.
  factory DoubleTapSeekLayer.forPlayer({
    Key? key,
    required BetterPlayerController controller,
    required Widget child,
  }) => DoubleTapSeekLayer(
    key: key,
    position: () => controller.videoPlayerController?.value.position,
    duration: () => controller.videoPlayerController?.value.duration,
    seekTo: controller.seekTo,
    child: child,
  );

  final Duration? Function() position;
  final Duration? Function() duration;
  final void Function(Duration target) seekTo;

  /// The player's controls.
  final Widget child;
  final Duration step;

  @override
  State<DoubleTapSeekLayer> createState() => _DoubleTapSeekLayerState();
}

class _DoubleTapSeekLayerState extends State<DoubleTapSeekLayer> {
  double? _lastDownX;
  double _width = 0;

  /// Where the last double tap sent the video, while the player may still
  /// report the old position (a second double tap adds to it).
  Duration? _pendingTarget;

  /// Runs while a following double tap still counts as the same run.
  Timer? _runTimer;

  /// The bubble: which side and the total moved in this run of taps.
  bool? _bubbleForward;
  int _bubbleSeconds = 0;
  Timer? _bubbleTimer;

  static const Duration _runWindow = Duration(milliseconds: 900);

  @override
  void dispose() {
    _bubbleTimer?.cancel();
    _runTimer?.cancel();
    super.dispose();
  }

  void _onDoubleTap() {
    final x = _lastDownX;
    if (x == null || _width <= 0) return;
    seekBy(forward: x >= _width / 2);
  }

  /// Moves [DoubleTapSeekLayer.step] forward or back, kept inside the video.
  void seekBy({required bool forward}) {
    final position = widget.position();
    final duration = widget.duration();
    if (position == null || duration == null || duration <= Duration.zero) {
      return;
    }
    final recent = _runTimer?.isActive ?? false;
    final from = recent && _pendingTarget != null ? _pendingTarget! : position;
    final ms =
        from.inMilliseconds + (forward ? 1 : -1) * widget.step.inMilliseconds;
    final target = Duration(
      milliseconds: math.max(0, math.min(ms, duration.inMilliseconds)),
    );
    _pendingTarget = target;
    _runTimer?.cancel();
    _runTimer = Timer(_runWindow, () {});
    widget.seekTo(target);

    final sameRun = recent && _bubbleForward == forward;
    setState(() {
      _bubbleForward = forward;
      _bubbleSeconds = (sameRun ? _bubbleSeconds : 0) + widget.step.inSeconds;
    });
    _bubbleTimer?.cancel();
    _bubbleTimer = Timer(const Duration(milliseconds: 700), () {
      if (mounted) setState(() => _bubbleForward = null);
    });
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        _width = constraints.maxWidth;
        return Listener(
          behavior: HitTestBehavior.translucent,
          onPointerDown: (event) => _lastDownX = event.localPosition.dx,
          child: Stack(
            fit: StackFit.expand,
            children: [
              BetterPlayerMultipleGestureDetector(
                onDoubleTap: _onDoubleTap,
                child: widget.child,
              ),
              IgnorePointer(
                child: Row(
                  // The screen's sides, not the reading direction.
                  textDirection: TextDirection.ltr,
                  children: [
                    Expanded(
                      child: _SeekBubble(
                        visible: _bubbleForward == false,
                        forward: false,
                        seconds: _bubbleSeconds,
                      ),
                    ),
                    Expanded(
                      child: _SeekBubble(
                        visible: _bubbleForward == true,
                        forward: true,
                        seconds: _bubbleSeconds,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

/// «10 ثوانٍ», «20 ثانية»…
String seekSecondsLabel(int seconds) =>
    seconds >= 3 && seconds <= 10 ? '$seconds ثوانٍ' : '$seconds ثانية';

class _SeekBubble extends StatelessWidget {
  const _SeekBubble({
    required this.visible,
    required this.forward,
    required this.seconds,
  });

  final bool visible;
  final bool forward;
  final int seconds;

  @override
  Widget build(BuildContext context) {
    return AnimatedOpacity(
      opacity: visible ? 1 : 0,
      duration: const Duration(milliseconds: 160),
      child: Center(
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          decoration: BoxDecoration(
            color: Colors.black.withValues(alpha: 0.45),
            borderRadius: BorderRadius.circular(40),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                forward
                    ? Icons.fast_forward_rounded
                    : Icons.fast_rewind_rounded,
                color: Colors.white,
                size: 28,
              ),
              Text(
                seekSecondsLabel(seconds),
                textDirection: TextDirection.rtl,
                style: GoogleFonts.cairo(
                  color: Colors.white,
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  height: 1.3,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
