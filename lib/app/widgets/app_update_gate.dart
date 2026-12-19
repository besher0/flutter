import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../core/common/helper/show_message.dart';
import '../../services/app_update_service.dart';

/// Asks the server for the admin's release policy at launch and whenever the
/// app comes back to the foreground, then:
/// - a mandatory update covers the app with a dialog that cannot be closed;
/// - an optional one is offered once per new version per app session, until
///   the user picks «تحديث الآن» or «لاحقاً».
///
/// ⚠️ The dialog is drawn above the whole app ([AppUpdateLayer], in
/// `MaterialApp.builder`), not pushed as a route: the check answers while the
/// splash is on screen, and the splash's `context.go(home)` replaced the
/// route stack, which removed a pushed dialog with it (the optional one
/// vanished at once; a mandatory one too, and since it counted as shown the
/// app was never blocked).
class AppUpdateGate with WidgetsBindingObserver {
  AppUpdateGate._();

  static final AppUpdateGate _instance = AppUpdateGate._();
  static bool _started = false;

  /// Coming back to the app re-checks at most this often.
  static const _recheckEvery = Duration(minutes: 30);

  /// The update offered now; null when none is shown.
  static final ValueNotifier<AppUpdateInfo?> shown = ValueNotifier(null);

  DateTime? _lastCheck;
  int? _offeredBuild;

  static void start() {
    if (_started) return;
    _started = true;
    WidgetsBinding.instance.addObserver(_instance);
    _instance._check();
  }

  /// «لاحقاً»: closes an optional update (a mandatory one stays).
  static void dismiss() {
    if (shown.value?.required ?? true) return;
    shown.value = null;
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) return;
    // A mandatory update stays on screen; nothing to ask again.
    if (shown.value?.required ?? false) return;
    final last = _lastCheck;
    if (last != null && DateTime.now().difference(last) < _recheckEvery) return;
    _check();
  }

  Future<void> _check() async {
    _lastCheck = DateTime.now();
    final info = await AppUpdateService.check();
    offer(info);
  }

  /// What a check's answer shows (also used by tests).
  @visibleForTesting
  static void offer(AppUpdateInfo? info) {
    if (info == null || !info.updateAvailable) return;
    if (info.required) {
      shown.value = info;
      return;
    }
    if (shown.value != null) return;
    if (_instance._offeredBuild == info.latestBuild) return;
    _instance._offeredBuild = info.latestBuild;
    shown.value = info;
  }

  @visibleForTesting
  static void resetForTest() {
    shown.value = null;
    _instance._offeredBuild = null;
  }
}

/// Draws the offered update ([AppUpdateGate.shown]) above [child], with a
/// barrier that blocks the app behind it. Above the navigator, so no page
/// change can remove it.
class AppUpdateLayer extends StatelessWidget {
  const AppUpdateLayer({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<AppUpdateInfo?>(
      valueListenable: AppUpdateGate.shown,
      child: child,
      builder: (context, info, child) {
        if (info == null) return child!;
        return Stack(
          children: [
            // Behind the dialog: hidden from accessibility and not focusable.
            ExcludeSemantics(child: ExcludeFocus(child: child!)),
            const Positioned.fill(
              child: ModalBarrier(dismissible: false, color: Colors.black54),
            ),
            Positioned.fill(child: _UpdateDialog(info: info)),
          ],
        );
      },
    );
  }
}

class _UpdateDialog extends StatelessWidget {
  const _UpdateDialog({required this.info});

  final AppUpdateInfo info;

  @override
  Widget build(BuildContext context) {
    final hasLink = info.storeUrl != null || info.downloadUrl != null;
    final title = info.required ? 'تحديث مطلوب' : 'تحديث متوفر';
    final body =
        info.message ??
        (info.required
            ? 'صدر إصدار جديد من التطبيق، ولا يمكن متابعة الاستخدام قبل تثبيته.'
            : 'صدر إصدار جديد من التطبيق فيه تحسينات وإصلاحات.');
    return Center(
      child: Directionality(
        textDirection: TextDirection.rtl,
        child: AlertDialog(
          title: Text(
            title,
            style: GoogleFonts.cairo(fontWeight: FontWeight.w800),
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(body, style: GoogleFonts.cairo(height: 1.5)),
              if (info.latestVersion != null) ...[
                const SizedBox(height: 8),
                Text(
                  'الإصدار الجديد: ${info.latestVersion}',
                  style: GoogleFonts.cairo(fontWeight: FontWeight.w700),
                ),
              ],
              if (!hasLink) ...[
                const SizedBox(height: 8),
                Text(
                  'تواصل مع الدعم للحصول على الإصدار الجديد.',
                  style: GoogleFonts.cairo(),
                ),
              ],
            ],
          ),
          actions: [
            if (!info.required)
              TextButton(
                onPressed: AppUpdateGate.dismiss,
                child: Text('لاحقاً', style: GoogleFonts.cairo()),
              ),
            if (hasLink)
              FilledButton(
                onPressed: () async {
                  final opened = await AppUpdateService.openUpdate(info);
                  if (!context.mounted) return;
                  if (!opened) {
                    AppMessenger.key.currentState?.showSnackBar(
                      const SnackBar(content: Text('تعذّر فتح رابط التحديث')),
                    );
                  } else {
                    AppUpdateGate.dismiss();
                  }
                },
                child: Text('تحديث الآن', style: GoogleFonts.cairo()),
              ),
          ],
        ),
      ),
    );
  }
}
