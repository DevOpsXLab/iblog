import 'dart:async';
import 'dart:convert';

import 'package:dio/dio.dart';

import '../env.dart';
import 'problem.dart';
import 'token_store.dart';

export 'page.dart';
export 'problem.dart';
export 'token_store.dart';

/// JSON over dio with Bearer auth, Accept-Language and RFC 9457 errors.
/// A 401 on an authenticated call triggers one shared POST /auth/refresh
/// (the token rotates) and a single retry.
class HttpClient {
  HttpClient({
    required this.tokens,
    required this.locale,
    this.onSessionExpired,
    String? baseUrl,
    Dio? dio,
  })  : base = baseUrl ?? apiBase,
        dio = dio ?? Dio();

  final TokenStore tokens;
  final String Function() locale;
  final void Function()? onSessionExpired;
  final String base;
  final Dio dio;
  Future<bool>? _refreshing;

  Options _opts(String method, {bool json = false}) {
    final h = <String, String>{'Accept': 'application/json', 'Accept-Language': locale()};
    final t = tokens.get();
    if (t != null) h['Authorization'] = 'Bearer ${t.token}';
    if (json) h['Content-Type'] = 'application/json';
    return Options(method: method, headers: h, responseType: ResponseType.plain, validateStatus: (_) => true);
  }

  static Map<String, Object?> _clean(Map<String, Object?>? q) {
    if (q == null) return const {};
    return {
      for (final e in q.entries)
        if (e.value != null && e.value != '') e.key: e.value.toString(),
    };
  }

  static Object? _decode(Response r) {
    if (r.statusCode == 204) return null;
    final text = r.data is String ? r.data as String : '';
    if (text.isEmpty) return null;
    try {
      return jsonDecode(text);
    } catch (_) {
      return {'title': text};
    }
  }

  Future<bool> _refresh() => _refreshing ??= () async {
        try {
          final t = tokens.get();
          if (t == null) return false;
          final r = await dio.request<String>(
            '$base/auth/refresh',
            options: Options(
              method: 'POST',
              headers: {'Accept': 'application/json', 'Authorization': 'Bearer ${t.token}'},
              responseType: ResponseType.plain,
              validateStatus: (_) => true,
            ),
          );
          if ((r.statusCode ?? 0) >= 300) return false;
          final body = _decode(r);
          final data = body is Map ? body['data'] : null;
          if (data is! Map || data['token'] is! String) return false;
          tokens.set(StoredToken(data['token'] as String, (data['expires_at'] ?? '') as String));
          return true;
        } catch (_) {
          return false;
        }
      }()
          .whenComplete(() => _refreshing = null);

  /// Sends a request and returns the decoded JSON body (null for 204).
  Future<Object?> call(
    String path, {
    String method = 'GET',
    Object? body,
    Map<String, Object?>? query,
    bool noRefresh = false,
    CancelToken? cancel,
  }) async {
    Future<Response<String>> send() => dio.request<String>(
          '$base$path',
          data: body == null ? null : jsonEncode(body),
          queryParameters: _clean(query),
          options: _opts(method, json: body != null),
          cancelToken: cancel,
        );

    final hadToken = tokens.get() != null;
    var r = await send();
    if (r.statusCode == 401 && hadToken && !noRefresh) {
      if (await _refresh()) {
        r = await send();
      } else {
        tokens.set(null);
        onSessionExpired?.call();
      }
    }
    final decoded = _decode(r);
    final status = r.statusCode ?? 0;
    if (status < 200 || status >= 300) {
      throw ApiError(status, decoded is Map<String, dynamic> ? decoded : null);
    }
    return decoded;
  }

  /// Parses the body with `f`; a shape mismatch becomes a [ContractError].
  Future<T> get<T>(String path, T Function(Object? body) f, {Map<String, Object?>? query, CancelToken? cancel}) async {
    final b = await call(path, query: query, cancel: cancel);
    return parse(path, b, f);
  }

  Future<T> send<T>(String path, String method, T Function(Object? body) f, {Object? body, bool noRefresh = false}) async {
    final b = await call(path, method: method, body: body, noRefresh: noRefresh);
    return parse(path, b, f);
  }

  static T parse<T>(String path, Object? body, T Function(Object? body) f) {
    try {
      return f(body);
    } on ApiError {
      rethrow;
    } catch (e) {
      throw ContractError(path, e);
    }
  }

  /// POST /uploads (multipart "file"); returns the URL to store.
  Future<String> upload(String filePath, {String? filename}) async {
    final form = FormData.fromMap({
      'file': await MultipartFile.fromFile(filePath, filename: filename ?? filePath.split('/').last),
    });
    final t = tokens.get();
    final r = await dio.post<String>(
      '$base/uploads',
      data: form,
      options: Options(
        headers: {if (t != null) 'Authorization': 'Bearer ${t.token}', 'Accept': 'application/json'},
        responseType: ResponseType.plain,
        validateStatus: (_) => true,
      ),
    );
    final b = _decode(r);
    final url = b is Map && b['data'] is Map ? (b['data'] as Map)['url'] : null;
    if ((r.statusCode ?? 0) >= 300 || url is! String || url.isEmpty) {
      throw ApiError(r.statusCode ?? 0, b is Map<String, dynamic> ? b : null);
    }
    return url;
  }
}
