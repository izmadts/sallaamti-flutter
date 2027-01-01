import 'dart:io';

import 'package:dio/dio.dart';
import 'package:package_info_plus/package_info_plus.dart';

import '../config/app_config.dart';
import '../storage/secure_store.dart';
import 'api_exception.dart';
import 'email_verification_gate.dart';

// Thin Dio wrapper: every request automatically carries the stored bearer
// token (if any) and Accept: application/json, and every failure is
// normalized into an ApiException before it reaches a repository or
// screen — nothing above this layer should ever touch a raw DioException.
class ApiClient {
  late final Dio _dio;

  /// Owner, 1 Jan 2027: set by AppUpdateWatcher; called when the server
  /// answers 426 (this build is below the admin's minimum).
  static void Function()? onUpdateRequired;

  ApiClient() {
    _dio = Dio(BaseOptions(
      baseUrl: AppConfig.apiBaseUrl,
      connectTimeout: const Duration(seconds: 15),
      // Multipart photo uploads (Nikah profile, wall posts, donation
      // receipts, etc.) need real headroom on a slow mobile connection —
      // without an explicit sendTimeout this defaulted to unlimited, which
      // sounds safer but actually meant a stalled upload hung forever
      // instead of failing with a clear, catchable error.
      sendTimeout: const Duration(seconds: 60),
      // 15s was tight for anything that makes the server do real work
      // after receiving the request (e.g. ImageOptimizer resizing/storing
      // an uploaded photo on shared hosting under load) — that's not a
      // connectivity problem at all, just a slow response, but it hit this
      // same timeout and used to show the exact same "check your internet"
      // message as an actual dropped connection.
      receiveTimeout: const Duration(seconds: 30),
      headers: {'Accept': 'application/json'},
    ));

    _dio.interceptors.add(InterceptorsWrapper(
      onRequest: (options, handler) async {
        final token = await SecureStore.readToken();
        if (token != null) {
          options.headers['Authorization'] = 'Bearer $token';
        }
        // Backend's SetApiLocale middleware reads this to pick which
        // language __('db.*') error/status messages come back in — without
        // it every API message is English regardless of the app's own
        // language switch.
        final locale = await SecureStore.readLocale();
        if (locale != null) {
          options.headers['X-Locale'] = locale;
        }
        // Lets the server send newer data only to builds that can read it.
        options.headers['X-App-Build'] = await _appBuild();
        // 30 Dec 2026: our own name, not Dart's default "Dart/3.x (dart:io)",
        // which the hosting firewall (Imunify360) can take for a bot.
        options.headers['User-Agent'] = 'SallaamtiApp/${options.headers['X-App-Build']} (Android)';
        handler.next(options);
      },
    ));
  }

  static String? _build;
  static Future<String> _appBuild() async {
    if (_build != null) return _build!;
    try {
      _build = (await PackageInfo.fromPlatform()).buildNumber;
    } catch (_) {
      _build = '0';
    }
    return _build!;
  }

  Future<Map<String, dynamic>> get(String path, {Map<String, dynamic>? query}) =>
      _request(() => _dio.get(path, queryParameters: query));

  Future<Map<String, dynamic>> post(String path, {Map<String, dynamic>? data}) =>
      _request(() => _dio.post(path, data: data));

  Future<Map<String, dynamic>> patch(String path, {Map<String, dynamic>? data}) =>
      _request(() => _dio.patch(path, data: data));

  Future<Map<String, dynamic>> delete(String path, {Map<String, dynamic>? query}) =>
      _request(() => _dio.delete(path, queryParameters: query));

  // Laravel reads booleans from multipart bodies via $request->boolean(),
  // which only recognizes string forms ('1'/'true'/'on'/'yes') — a Dart
  // `bool` serialized as FormData would arrive as the literal text "true",
  // which boolean() also accepts, but converting explicitly here avoids
  // relying on that overlap for values like `0`/`false`.
  Future<Map<String, dynamic>> postMultipart(
    String path, {
    Map<String, dynamic> fields = const {},
    Map<String, dynamic> files = const {},
  }) async {
    final map = <String, dynamic>{};
    fields.forEach((key, value) {
      if (value == null) return;
      if (value is bool) {
        map[key] = value ? '1' : '0';
      } else if (value is List) {
        for (final item in value) {
          map.putIfAbsent('$key[]', () => <String>[]);
          (map['$key[]'] as List).add(item.toString());
        }
      } else {
        map[key] = value.toString();
      }
    });

    for (final entry in files.entries) {
      final value = entry.value;
      if (value is List<File>) {
        map[entry.key] = await Future.wait(value.map(
          (file) => MultipartFile.fromFile(file.path, filename: file.path.split(Platform.pathSeparator).last),
        ));
      } else if (value is File) {
        map[entry.key] = await MultipartFile.fromFile(value.path, filename: value.path.split(Platform.pathSeparator).last);
      }
    }

    // Uploads get more time than ordinary calls (14 Dec 2026): on a weak
    // mobile connection a Wall post with pictures timed out every try.
    return _request(() => _dio.post(
          path,
          data: FormData.fromMap(map),
          options: Options(sendTimeout: const Duration(seconds: 180), receiveTimeout: const Duration(seconds: 90)),
        ));
  }

  Future<Map<String, dynamic>> _request(Future<Response> Function() call) async {
    Response response;
    try {
      response = await call();
    } on DioException catch (e) {
      final urdu = await SecureStore.readLocale() == 'ur';

      // A genuinely dropped/unreachable connection vs. a request that got
      // through but took too long to finish — these have different causes
      // (the device's own network vs. a slow upload or a busy server) and
      // telling a user to "check your internet" for the second one is
      // often just wrong, so they're kept as separate messages.
      if (e.type == DioExceptionType.connectionError) {
        throw ApiException.network(urdu: urdu);
      }
      if (e.type == DioExceptionType.connectionTimeout ||
          e.type == DioExceptionType.sendTimeout ||
          e.type == DioExceptionType.receiveTimeout) {
        throw ApiException.timeout(urdu: urdu);
      }
      if (e.response?.statusCode == 426) onUpdateRequired?.call();
      final exception = ApiException.fromResponseData(e.response?.data, e.response?.statusCode, urdu: urdu);
      // 16 Nov 2026 fix — pop the verification dialog itself the instant
      // this specific block happens, anywhere in the app, instead of
      // leaving the member with only prose and no way to act on it.
      maybeShowEmailVerificationGate(exception.code);
      throw exception;
    }

    // A 2xx response isn't guaranteed to be the JSON object we expect — a
    // proxy/server error page (HTML), an empty body, or a JSON array/string
    // would all fail a bare `as Map`, and that TypeError isn't a
    // DioException, so it used to skip the catch above entirely and reach
    // a screen as a completely opaque, unlabeled crash. Normalizing it into
    // an ApiException here keeps the "every failure carries a real,
    // specific message" guarantee for this one remaining gap too.
    if (response.data is! Map) {
      final urdu = await SecureStore.readLocale() == 'ur';
      throw ApiException(
        message: urdu
            ? 'سرور سے غیر متوقع جواب ملا (اسٹیٹس ${response.statusCode ?? '?'})۔ براہ کرم دوبارہ کوشش کریں۔'
            : 'Unexpected response from the server (status ${response.statusCode ?? '?'}). Please try again.',
        statusCode: response.statusCode,
      );
    }
    return Map<String, dynamic>.from(response.data as Map);
  }
}
