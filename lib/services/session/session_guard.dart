import 'dart:async';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter/widgets.dart';
import 'package:get_it/get_it.dart';

import '../../app/widgets/logout_confirmation_dialog.dart';
import '../../core/api/methods/get.dart';
import '../../core/api/client_config.dart';
import '../../core/api/detect_server.dart';
import '../../core/common/constant/configuration/url_routes.dart';
import '../../core/common/helper/show_message.dart';
import '../../core/di/di_container.dart';
import '../../core/routes/router.dart';
import '../../core/storage/prefs_repository.dart';

/// Signs the user out on a device whose session the server ended: a password
/// reset through «نسيت كلمة المرور» (on the phone or on Windows) ends every
/// session issued before it, an admin reset of a student's device binding
/// ends that device's, and a deleted account ends all of them.
///
/// The server answers 401 to any request of such a session. This app hears
/// it in [SessionEndedInterceptor] (every backend request), so an open app
/// signs out at its next request, and [SessionWatcher] makes one when the app
/// starts, comes back, and every few minutes while it is in front, so an idle
/// page signs out too. A closed app signs out when it is opened (the splash's
/// profile request). Offline, nothing can be known until the connection is
/// back.
abstract final class SessionGuard {
  static bool _ending = false;

  /// Tests replace the sign-out (it recreates every dependency).
  @visibleForTesting
  static Future<void> Function(String message)? debugSignOut;

  /// Shown when the server's own message is not Arabic (passport's
  /// «Unauthorized» for an expired or malformed token).
  static const fallbackMessage = 'انتهت جلستك، سجّل الدخول من جديد.';

  /// The codes of the server's «session ended» 401s. Passport's own 401
  /// (expired or bad token) and older servers' password-reset one have no
  /// code; other 401s carry theirs (a student-only feature answers a teacher
  /// `UNAUTHENTICATED`) and must not sign out.
  static const sessionEndCodes = {
    'AUTH_SESSION_ENDED',
    'AUTH_SESSION_DEVICE_MISMATCH',
  };

  /// A session-ended 401 from the backend to a request made with the current
  /// session. Sign-in and sign-up answer 401 to wrong details: never one.
  static bool endsSession(DioException error) {
    if (error.response?.statusCode != HttpStatus.unauthorized) return false;
    final code = codeOf(error.response?.data);
    if (code != null && !sessionEndCodes.contains(code)) return false;
    final request = error.requestOptions;
    if (request.uri.host != MasterUrlRoutes.baseUri.host) return false;
    final path = request.uri.path;
    if (path.endsWith('/${EndPoints.loginEp}') ||
        path.contains('/auth/register')) {
      return false;
    }
    final String? token;
    try {
      token = GetIt.I<PrefsRepository>().token;
    } catch (_) {
      return false; // Dependencies are being recreated (a sign-out).
    }
    if (token == null) return false;
    // A request still using a session that was replaced (signed out and in
    // again meanwhile) must not end the new one.
    return bearerOf(request.headers) == token;
  }

  /// The code of a backend error. The server's exception filter puts the
  /// thrown body under `details` (`{errorCode, message, details: {code, …}}`);
  /// its `errorCode` is no help (passport's 401 gets «INTERNAL_SERVER_ERROR»).
  /// A top-level `code` is read too.
  static Object? codeOf(Object? body) {
    if (body is! Map) return null;
    final details = body['details'];
    return body['code'] ?? (details is Map ? details['code'] : null);
  }

  /// The token of an `Authorization: Bearer …` header, whatever its case.
  static String? bearerOf(Map<String, dynamic> headers) {
    for (final entry in headers.entries) {
      if (entry.key.toLowerCase() != HttpHeaders.authorizationHeader) continue;
      final value = '${entry.value}';
      return value.startsWith('Bearer ') ? value.substring(7) : null;
    }
    return null;
  }

  /// The server's reason when it is Arabic, else [fallbackMessage].
  static String messageOf(Object? body) {
    final message = body is Map ? body['message'] : null;
    final text = message is List
        ? message.whereType<String>().join('، ')
        : message is String
        ? message
        : '';
    return RegExp(r'[\u0600-\u06FF]').hasMatch(text)
        ? text.trim()
        : fallbackMessage;
  }

  /// Signs out (like «تسجيل الخروج»: downloads stay on the device) and opens
  /// the sign-in page with [message]. Several failing requests sign out once.
  static Future<void> endSession(String message) async {
    if (_ending) return;
    final prefs = GetIt.I<PrefsRepository>();
    if (prefs.token == null) return;
    _ending = true;
    try {
      final override = debugSignOut;
      if (override != null) return await override(message);
      await prefs.clearUser();
      clearAllBlocs();
      await resetDependencies();
      GRouter.router.go(GRouter.config.applicationRoutes.login);
      showMessage(message);
    } finally {
      _ending = false;
    }
  }
}

/// Hears the server ending this session (see [SessionGuard]).
class SessionEndedInterceptor extends Interceptor {
  @override
  void onError(DioException err, ErrorInterceptorHandler handler) {
    if (SessionGuard.endsSession(err)) {
      unawaited(
        SessionGuard.endSession(SessionGuard.messageOf(err.response?.data)),
      );
    }
    handler.next(err);
  }
}

/// Asks the server whether the session still works (`GET auth/session`) when
/// the app comes back to the front and every [interval] while it stays there;
/// a 401 signs out through [SessionEndedInterceptor]. Network errors and an
/// older server without the route (404) change nothing.
class SessionWatcher with WidgetsBindingObserver {
  SessionWatcher._();

  static final SessionWatcher instance = SessionWatcher._();

  static const interval = Duration(minutes: 3);

  /// Coming back more often than this asks once.
  static const minGap = Duration(seconds: 30);

  Timer? _timer;
  DateTime? _lastCheck;
  bool _started = false;

  void start() {
    if (_started) return;
    _started = true;
    WidgetsBinding.instance.addObserver(this);
    _schedule();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      final last = _lastCheck;
      if (last == null || DateTime.now().difference(last) >= minGap) {
        unawaited(check());
      }
      _schedule();
    } else if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.hidden) {
      // No checks in the background; one is made on coming back.
      _timer?.cancel();
      _timer = null;
    }
  }

  void _schedule() {
    _timer?.cancel();
    _timer = Timer.periodic(interval, (_) => unawaited(check()));
  }

  Future<void> check() async {
    try {
      if (GetIt.I<PrefsRepository>().token == null) return;
    } catch (_) {
      return;
    }
    _lastCheck = DateTime.now();
    final request = GetClient<bool>(
      serverName: ServerName.master,
      requestPrams: RequestConfig(
        endpoint: EndPoints.sessionEP,
        response: ResponseValue(returnValueOnSuccess: true),
      ),
    );
    try {
      await request();
    } catch (_) {
      // A 401 already signed out in the interceptor; anything else (offline,
      // an older server) waits for the next check.
    }
  }
}
