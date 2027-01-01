import 'package:coursaty_student_and_teacher/core/common/constant/configuration/url_routes.dart';
import 'package:coursaty_student_and_teacher/core/storage/prefs_repository.dart';
import 'package:coursaty_student_and_teacher/services/session/session_guard.dart';
import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get_it/get_it.dart';

class _Prefs implements PrefsRepository {
  _Prefs(this.token);

  @override
  final String? token;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// A body as the deployed server sends it (its exception filter wraps what
/// was thrown in `details`), checked live on 2027-01-01.
Map<String, Object?> _served(
  Map<String, Object?> thrown, {
  String? errorCode,
}) => {
  'timestamp': '2027-01-01T10:30:04.877Z',
  'path': '/v2/users/me',
  'errorCode': errorCode ?? thrown['error'] ?? 'INTERNAL_SERVER_ERROR',
  'message': thrown['message'],
  'correlationId': 'x',
  'details': thrown,
};

DioException _error({
  int status = 401,
  Object? body = const {'message': 'Unauthorized', 'statusCode': 401},
  String path = '/v2/users/me',
  String? host,
  String? bearer = 'current-token',
}) {
  final request = RequestOptions(
    path: Uri(
      scheme: 'https',
      host: host ?? MasterUrlRoutes.baseUri.host,
      path: path,
    ).toString(),
    headers: {if (bearer != null) 'authorization': 'Bearer $bearer'},
  );
  return DioException(
    requestOptions: request,
    response: Response(requestOptions: request, statusCode: status, data: body),
  );
}

void main() {
  setUp(() {
    GetIt.I.registerSingleton<PrefsRepository>(_Prefs('current-token'));
  });
  tearDown(() => GetIt.I.reset());

  group('a 401 ends the session', () {
    test('after a password reset (older server: no code)', () {
      expect(
        SessionGuard.endsSession(
          _error(
            body: {'message': 'تم تغيير كلمة المرور، سجّل الدخول من جديد'},
          ),
        ),
        isTrue,
      );
    });

    test('with the server\'s session codes', () {
      for (final code in SessionGuard.sessionEndCodes) {
        expect(
          SessionGuard.endsSession(_error(body: {'code': code})),
          isTrue,
          reason: code,
        );
      }
    });

    test('for an expired or bad token (passport\'s own answer)', () {
      expect(SessionGuard.endsSession(_error()), isTrue);
    });

    test('with the server\'s real bodies (code under details)', () {
      expect(
        SessionGuard.endsSession(
          _error(
            body: _served({
              'message': 'تم تغيير كلمة المرور، سجّل الدخول من جديد',
              'error': 'AUTH_SESSION_ENDED',
              'code': 'AUTH_SESSION_ENDED',
            }),
          ),
        ),
        isTrue,
      );
      expect(
        SessionGuard.endsSession(
          _error(body: _served({'message': 'Unauthorized', 'statusCode': 401})),
        ),
        isTrue,
      );
    });
  });

  group('never signs out', () {
    test('on other statuses', () {
      expect(SessionGuard.endsSession(_error(status: 403)), isFalse);
      expect(SessionGuard.endsSession(_error(status: 500)), isFalse);
    });

    test('on a 401 with another code (a student-only feature)', () {
      expect(
        SessionGuard.endsSession(_error(body: {'code': 'UNAUTHENTICATED'})),
        isFalse,
      );
      expect(
        SessionGuard.endsSession(
          _error(
            body: _served({
              'message': 'هذه الميزة للطلاب فقط',
              'error': 'UNAUTHENTICATED',
              'code': 'UNAUTHENTICATED',
            }),
          ),
        ),
        isFalse,
      );
    });

    test('on wrong sign-in or sign-up details', () {
      expect(SessionGuard.endsSession(_error(path: '/v2/auth/login')), isFalse);
      expect(
        SessionGuard.endsSession(_error(path: '/v2/auth/register-complete')),
        isFalse,
      );
    });

    test('for another host (Bunny, the CDN)', () {
      expect(
        SessionGuard.endsSession(_error(host: 'video.bunnycdn.com')),
        isFalse,
      );
    });

    test('for a request of an older session or without one', () {
      expect(SessionGuard.endsSession(_error(bearer: 'old-token')), isFalse);
      expect(SessionGuard.endsSession(_error(bearer: null)), isFalse);
    });

    test('when signed out already (guest)', () async {
      await GetIt.I.reset();
      GetIt.I.registerSingleton<PrefsRepository>(_Prefs(null));
      expect(SessionGuard.endsSession(_error()), isFalse);
    });
  });

  test('shows the server reason when Arabic, else a plain one', () {
    expect(
      SessionGuard.messageOf({
        'message': 'تم تغيير كلمة المرور، سجّل الدخول من جديد',
      }),
      'تم تغيير كلمة المرور، سجّل الدخول من جديد',
    );
    expect(
      SessionGuard.messageOf({'message': 'Unauthorized'}),
      SessionGuard.fallbackMessage,
    );
    expect(SessionGuard.messageOf(null), SessionGuard.fallbackMessage);
  });

  test('reads the bearer token whatever the header case', () {
    expect(SessionGuard.bearerOf({'Authorization': 'Bearer abc'}), 'abc');
    expect(SessionGuard.bearerOf({'authorization': 'Bearer abc'}), 'abc');
    expect(SessionGuard.bearerOf({'accept': 'json'}), isNull);
  });

  group('signing out', () {
    late List<String> signedOut;
    late Completer<void> release;

    setUp(() {
      signedOut = [];
      release = Completer<void>();
      SessionGuard.debugSignOut = (message) async {
        signedOut.add(message);
        await release.future;
      };
    });
    tearDown(() => SessionGuard.debugSignOut = null);

    Dio dio(int status, Object body) => Dio()
      ..httpClientAdapter = _Adapter(status, body)
      ..interceptors.add(SessionEndedInterceptor());

    Future<void> call(Dio client) async {
      try {
        await client.getUri(
          Uri.https(MasterUrlRoutes.baseUri.host, '/v2/users/me'),
          options: Options(headers: {'Authorization': 'Bearer current-token'}),
        );
      } on DioException catch (_) {}
    }

    test('requests failing together sign out once, with the reason', () async {
      final client = dio(401, {
        'code': 'AUTH_SESSION_ENDED',
        'message': 'تم تغيير كلمة المرور، سجّل الدخول من جديد',
      });

      await Future.wait([call(client), call(client), call(client)]);
      expect(signedOut, ['تم تغيير كلمة المرور، سجّل الدخول من جديد']);
      release.complete();
    });

    test('other errors do not sign out', () async {
      await call(dio(500, {'message': 'x'}));
      await call(dio(401, {'code': 'UNAUTHENTICATED', 'message': 'x'}));
      expect(signedOut, isEmpty);
      release.complete();
    });
  });
}

class _Adapter implements HttpClientAdapter {
  _Adapter(this.status, this.body);

  final int status;
  final Object body;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async => ResponseBody.fromString(
    jsonEncode(body),
    status,
    headers: {
      Headers.contentTypeHeader: [Headers.jsonContentType],
    },
  );

  @override
  void close({bool force = false}) {}
}
