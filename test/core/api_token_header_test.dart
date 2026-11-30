import 'dart:io';

import 'package:coursaty_student_and_teacher/core/api/client_config.dart';
import 'package:coursaty_student_and_teacher/core/api/methods/get.dart';
import 'package:coursaty_student_and_teacher/core/storage/prefs_repository.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get_it/get_it.dart';

class _Prefs implements PrefsRepository {
  @override
  String? token;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// The bearer token belongs to each request, never to the shared Dio: it
/// used to stay there after a sign-out (a guest then got 401 until the app
/// restarted) and to go with file downloads to the CDN.
void main() {
  final prefs = _Prefs();
  final dio = Dio();

  setUpAll(() {
    GetIt.I
      ..registerSingleton<PrefsRepository>(prefs)
      ..registerSingleton<Dio>(dio);
  });

  tearDownAll(() => GetIt.I.reset());

  GetClient<int> request() => GetClient(
    requestPrams: RequestConfig(
      endpoint: 'x',
      response: ResponseValue(returnValueOnSuccess: 1),
    ),
  );

  test('a signed-in request carries the token', () {
    prefs.token = 'abc';
    expect(
      request().options.headers?[HttpHeaders.authorizationHeader],
      'Bearer abc',
    );
  });

  test('the token stays out of the shared Dio and ends with sign-out', () {
    prefs.token = 'abc';
    request();
    expect(
      dio.options.headers,
      isNot(contains(HttpHeaders.authorizationHeader)),
    );

    prefs.token = null;
    expect(
      request().options.headers,
      isNot(contains(HttpHeaders.authorizationHeader)),
    );
  });
}
