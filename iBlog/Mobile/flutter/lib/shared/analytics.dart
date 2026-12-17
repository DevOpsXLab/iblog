import 'dart:convert';
import 'dart:math';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'env.dart';
import 'providers.dart';

const _visitorKey = 'iblog.visitor';

String _uuid() {
  final r = Random.secure();
  final b = List<int>.generate(16, (_) => r.nextInt(256));
  b[6] = (b[6] & 0x0f) | 0x40;
  b[8] = (b[8] & 0x3f) | 0x80;
  final h = b.map((x) => x.toRadixString(16).padLeft(2, '0')).join();
  return '${h.substring(0, 8)}-${h.substring(8, 12)}-${h.substring(12, 16)}-${h.substring(16, 20)}-${h.substring(20)}';
}

final analyticsProvider = Provider((ref) => Analytics(ref));

/// Sends events to gateway POST /api/events (api-gateway TrackEvent), which
/// lands them in the ClickHouse warehouse. Nothing leaves the device without
/// "all" consent; the random visitor id exists only after consent.
class Analytics {
  Analytics(this.ref);
  final Ref ref;
  final _dio = Dio();
  String _lastPath = '';

  void pageView(String path) {
    if (path == _lastPath) return;
    _lastPath = path;
    _send({'name': 'page_view', 'path': path});
  }

  void readTime(int postId, int seconds) => _send({'name': 'read_time', 'post_id': postId, 'value': seconds});
  void signupOpen() => _send({'name': 'signup_open'});

  void _send(Map<String, Object> e) {
    if (ref.read(consentProvider) != 'all') return;
    final sp = ref.read(sharedPrefsProvider);
    var visitor = sp.getString(_visitorKey);
    if (visitor == null) {
      visitor = _uuid();
      sp.setString(_visitorKey, visitor);
    }
    final tok = ref.read(tokenStoreProvider).get();
    _dio
        .post<void>(
          '$apiBase/events',
          data: jsonEncode({...e, 'visitor': visitor, 'lang': ref.read(langProvider), 'referrer': ''}),
          options: Options(headers: {
            'Content-Type': 'application/json',
            if (tok != null) 'Authorization': 'Bearer ${tok.token}',
          }),
        )
        .catchError((_) => Response<void>(requestOptions: RequestOptions()));
  }
}
