import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get_it/get_it.dart';
import 'package:google_fonts/google_fonts.dart';

import '../platform/app_platform.dart';
import '../storage/prefs_repository.dart';
import '../theme/app_colors.dart';

/// The Windows runner's security channel (windows/runner/windows_security.cpp).
abstract final class WindowsSecurity {
  static const _channel = MethodChannel('coursaty/windows_security');

  /// Windows' MachineGuid (the PC's login device id is derived from it).
  static Future<String?> machineId() async {
    if (!AppPlatform.isWindows) return null;
    try {
      final id = await _channel.invokeMethod<String>('getMachineId');
      return id == null || id.isEmpty ? null : id;
    } catch (error) {
      debugPrint('machine id unavailable: ${error.runtimeType}');
      return null;
    }
  }

  /// Hides the window from screenshots, recordings and screen sharing.
  /// Returns the mode Windows applied ("exclude", "monitor", "none", "failed").
  static Future<String> setCaptureProtection(bool on) async {
    if (!AppPlatform.isWindows) return 'none';
    try {
      return await _channel.invokeMethod<String>('setCaptureProtection', on) ??
          'failed';
    } catch (error) {
      debugPrint('capture protection unavailable: ${error.runtimeType}');
      return 'failed';
    }
  }

  static Future<DisplayState?> displayState() async {
    if (!AppPlatform.isWindows) return null;
    try {
      final raw = await _channel.invokeMapMethod<String, Object?>(
        'getDisplayState',
      );
      return raw == null ? null : DisplayState.fromMap(raw);
    } catch (error) {
      debugPrint('display state unavailable: ${error.runtimeType}');
      return null;
    }
  }

  /// Display changes pushed by the runner (WM_DISPLAYCHANGE).
  static void onDisplayChanged(void Function(DisplayState state) listener) {
    _channel.setMethodCallHandler((call) async {
      if (call.method == 'displayChanged' && call.arguments is Map) {
        listener(
          DisplayState.fromMap(
            Map<String, Object?>.from(call.arguments as Map),
          ),
        );
      }
    });
  }
}

/// What shows the desktop right now.
@immutable
class DisplayState {
  const DisplayState({
    required this.activeDisplays,
    required this.remoteSession,
  });

  factory DisplayState.fromMap(Map<String, Object?> map) => DisplayState(
    activeDisplays: (map['activeDisplays'] as num?)?.toInt() ?? 1,
    remoteSession: map['remoteSession'] == true,
  );

  /// Screens showing the desktop: 2+ with a second screen, a projector or a
  /// wireless display, extended or duplicated (-1: unknown).
  final int activeDisplays;

  /// Shown through Remote Desktop.
  final bool remoteSession;

  /// The app's content would show somewhere other than this screen.
  bool get exposesContent => activeDisplays > 1 || remoteSession;

  @override
  bool operator ==(Object other) =>
      other is DisplayState &&
      other.activeDisplays == activeDisplays &&
      other.remoteSession == remoteSession;

  @override
  int get hashCode => Object.hash(activeDisplays, remoteSession);
}

/// Windows: protects students' and guests' content (not teachers').
/// - The window is excluded from every screenshot, recording and share.
/// - While a second screen, projector, wireless display or remote session
///   is active, the app is covered and its content is not drawn at all
///   (an extra screen is not a capture: Windows would show it there).
/// Rechecked on every display change and every 2 seconds (sign-in and
/// sign-out change who is using the app).
class WindowsContentGuard extends StatefulWidget {
  const WindowsContentGuard({super.key, required this.child});

  final Widget child;

  /// Content is protected unless a teacher is signed in.
  @visibleForTesting
  static bool shouldProtect(PrefsRepository prefs) {
    final teacherSignedIn =
        prefs.token != null && !prefs.isGuest && !prefs.isStudent;
    return !teacherSignedIn;
  }

  @override
  State<WindowsContentGuard> createState() => _WindowsContentGuardState();
}

class _WindowsContentGuardState extends State<WindowsContentGuard> {
  Timer? _timer;
  bool? _protecting;
  DisplayState? _display;

  @override
  void initState() {
    super.initState();
    if (!AppPlatform.isWindows) return;
    WindowsSecurity.onDisplayChanged((state) {
      if (mounted) setState(() => _display = state);
    });
    _check();
    _timer = Timer.periodic(const Duration(seconds: 2), (_) => _check());
  }

  Future<void> _check() async {
    final protect = WindowsContentGuard.shouldProtect(
      GetIt.I<PrefsRepository>(),
    );
    if (protect != _protecting) {
      _protecting = protect;
      await WindowsSecurity.setCaptureProtection(protect);
    }
    final display = await WindowsSecurity.displayState();
    if (!mounted) return;
    if (display != _display || protect != _protecting) {
      setState(() => _display = display);
    } else {
      setState(() {});
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!AppPlatform.isWindows) return widget.child;
    final blocked =
        (_protecting ?? true) && (_display?.exposesContent ?? false);
    if (!blocked) return widget.child;
    // The content is not built at all while it could show elsewhere.
    return _ExtraDisplayNotice(remote: _display?.remoteSession ?? false);
  }
}

class _ExtraDisplayNotice extends StatelessWidget {
  const _ExtraDisplayNotice({required this.remote});

  final bool remote;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Material(
        color: scheme.surface,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 520),
            child: Padding(
              padding: const EdgeInsets.all(32),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 96,
                    height: 96,
                    decoration: BoxDecoration(
                      color: AppColors.secondary.withValues(alpha: 0.14),
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      remote
                          ? Icons.screen_share_outlined
                          : Icons.connected_tv_rounded,
                      size: 46,
                      color: AppColors.secondary,
                    ),
                  ),
                  const SizedBox(height: 24),
                  Text(
                    remote
                        ? 'تم اكتشاف اتصال عن بُعد'
                        : 'تم اكتشاف شاشة إضافية',
                    textAlign: TextAlign.center,
                    style: GoogleFonts.cairo(
                      fontSize: 22,
                      fontWeight: FontWeight.w800,
                      color: scheme.onSurface,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    remote
                        ? 'لحماية المحتوى لا يمكن استخدام كورساتي عبر سطح المكتب البعيد. افتح التطبيق مباشرة على حاسوبك للمتابعة.'
                        : 'لحماية المحتوى لا يمكن عرض كورساتي أثناء توصيل شاشة خارجية أو جهاز عرض أو شاشة لاسلكية. افصل الشاشة الإضافية وسيعود التطبيق تلقائياً.',
                    textAlign: TextAlign.center,
                    style: GoogleFonts.cairo(
                      fontSize: 15,
                      height: 1.7,
                      color: AppColors.greyDark,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
