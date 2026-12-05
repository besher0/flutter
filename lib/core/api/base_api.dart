import 'dart:io';

import 'package:dio/dio.dart';
import 'package:get_it/get_it.dart';
import '../storage/prefs_repository.dart';
import 'handling_exception.dart';

abstract class BaseApi<T> with HandlingExceptionRequest {
  BaseApi() {
    final String? token = GetIt.I<PrefsRepository>().token;
    // This request's own headers. ⚠️ They used to be written into the shared
    // Dio's defaults, so the token outlived a sign-out (a guest then got
    // 401 "Invalid token" until the app restarted) and went with every other
    // request on that Dio, file downloads from the CDN included.
    options = Options(
      headers: {
        ...client.options.headers,
        if (token != null) HttpHeaders.authorizationHeader: 'Bearer $token',
        'User-Agent':
            'device OS:${Platform.isAndroid ? 'Android' : 'IOS'} , application version: 1.0.0',
      },
    );
  }

  final client = GetIt.I<Dio>();

  late Options options;

  Future<T> call();
}
