import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Last good response bodies of read-only endpoints, so feeds and opened
/// stories still show without a network. Keeps the newest [max] entries.
class OfflineCache {
  OfflineCache(this._sp, {this.max = 40});
  final SharedPreferences _sp;
  final int max;

  static const _prefix = 'iblog.cache.';
  static const _index = 'iblog.cache.index';

  List<String> get _keys => _sp.getStringList(_index) ?? const [];

  void put(String key, Object? body) {
    if (body == null) return;
    _sp.setString('$_prefix$key', jsonEncode(body));
    final keys = [key, ..._keys.where((k) => k != key)];
    for (final old in keys.skip(max)) {
      _sp.remove('$_prefix$old');
    }
    _sp.setStringList(_index, keys.take(max).toList());
  }

  Object? get(String key) {
    final raw = _sp.getString('$_prefix$key');
    if (raw == null) return null;
    try {
      return jsonDecode(raw);
    } catch (_) {
      return null;
    }
  }

  void clear() {
    for (final k in _keys) {
      _sp.remove('$_prefix$k');
    }
    _sp.remove(_index);
  }

  /// Runs `load`; caches the body on success, serves the cached body when the
  /// network is unreachable. Server errors (ApiError) are never masked.
  Future<Object?> through(String key, Future<Object?> Function() load) async {
    try {
      final body = await load();
      put(key, body);
      return body;
    } on DioException catch (e) {
      final offline = e.type == DioExceptionType.connectionError ||
          e.type == DioExceptionType.connectionTimeout ||
          e.type == DioExceptionType.receiveTimeout ||
          e.type == DioExceptionType.unknown;
      final cached = offline ? get(key) : null;
      if (cached == null) rethrow;
      return cached;
    }
  }
}
