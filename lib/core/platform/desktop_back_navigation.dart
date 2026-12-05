import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../../features/home/presentation/widgets/desktop_shell.dart';
import 'package:get_it/get_it.dart';

import '../routes/router.dart';
import '../storage/prefs_repository.dart';
import 'app_platform.dart';

/// Desktop: "back" as in the Windows explorer — Backspace, Alt+Left and the
/// mouse's back button go back one page (or close the dialog on top). In the
/// teacher's shell, back from a section returns to the home section. Never
/// while typing: Backspace in a text field still deletes. Phones get the
/// child unchanged (they have their own back button).
class DesktopBackNavigation extends StatefulWidget {
  const DesktopBackNavigation({super.key, required this.child});

  final Widget child;

  @override
  State<DesktopBackNavigation> createState() => _DesktopBackNavigationState();
}

class _DesktopBackNavigationState extends State<DesktopBackNavigation> {
  @override
  void initState() {
    super.initState();
    if (AppPlatform.isDesktop) HardwareKeyboard.instance.addHandler(_onKey);
  }

  @override
  void dispose() {
    if (AppPlatform.isDesktop) HardwareKeyboard.instance.removeHandler(_onKey);
    super.dispose();
  }

  bool _onKey(KeyEvent event) {
    if (event is! KeyDownEvent) return false;
    final keyboard = HardwareKeyboard.instance;
    final backspace =
        event.logicalKey == LogicalKeyboardKey.backspace &&
        !keyboard.isControlPressed &&
        !keyboard.isAltPressed &&
        !keyboard.isShiftPressed;
    final altLeft =
        event.logicalKey == LogicalKeyboardKey.arrowLeft &&
        keyboard.isAltPressed;
    if (!backspace && !altLeft) return false;
    if (backspace && isTyping()) return false;
    return goBack();
  }

  /// A text field has the keyboard focus.
  static bool isTyping() {
    final focused = FocusManager.instance.primaryFocus?.context;
    if (focused == null) return false;
    return focused.widget is EditableText ||
        focused.findAncestorStateOfType<EditableTextState>() != null;
  }

  /// Goes back one step; false when there is nowhere to go.
  static bool goBack() {
    final navigator = GRouter.router.routerDelegate.navigatorKey.currentState;
    if (navigator == null) return false;
    if (navigator.canPop()) {
      // maybePop: a page that guards its back (unsaved upload…) still can.
      navigator.maybePop();
      return true;
    }
    // On the home screen: back from a section is the home section (never the
    // "close the app?" question the phone's back button asks there).
    if (GetIt.I<PrefsRepository>().isStudent) {
      StudentShellNavigation.requested.value = StudentSection.home;
    } else {
      TeacherShellNavigation.requested.value = TeacherSection.home;
    }
    return true;
  }

  @override
  Widget build(BuildContext context) {
    if (!AppPlatform.isDesktop) return widget.child;
    return Listener(
      behavior: HitTestBehavior.translucent,
      onPointerDown: (event) {
        if (event.kind == PointerDeviceKind.mouse &&
            event.buttons == kBackMouseButton) {
          goBack();
        }
      },
      child: widget.child,
    );
  }
}

/// For tests: the "is the user typing" rule.
@visibleForTesting
abstract final class DesktopBackNavigationTestHooks {
  static bool isTyping() => _DesktopBackNavigationState.isTyping();
}
