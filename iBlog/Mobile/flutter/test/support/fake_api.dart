import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:iblog_mobile/app/app.dart';
import 'package:iblog_mobile/app/router.dart';
import 'package:iblog_mobile/shared/http/client.dart';
import 'package:iblog_mobile/shared/providers.dart';
import 'package:shared_preferences/shared_preferences.dart';

typedef Handler = (int, Object?) Function(RequestOptions o, Map<String, dynamic>? body);

class Call {
  Call(this.method, this.path, this.query, this.body);
  final String method, path;
  final Map<String, dynamic> query;
  final Map<String, dynamic>? body;
  @override
  String toString() => '$method $path ${body ?? ''}';
}

/// In-memory gateway: routes are "METHOD /path" with `:param` segments.
/// Unknown GETs answer an empty page; unknown writes answer 204.
class FakeApi implements HttpClientAdapter {
  final routes = <String, Handler>{};
  final calls = <Call>[];

  void on(String route, Handler h) => routes[route] = h;
  void json(String route, Object body, [int status = 200]) => routes[route] = (_, _) => (status, body);

  Iterable<Call> called(String method, String path) => calls.where((c) => c.method == method && c.path == path);

  Handler? _match(String method, String path) {
    for (final e in routes.entries) {
      final parts = e.key.split(' ');
      if (parts[0] != method) continue;
      final pat = RegExp('^${parts[1].replaceAllMapped(RegExp(r':\w+'), (_) => '[^/]+')}\$');
      if (pat.hasMatch(path)) return e.value;
    }
    return null;
  }

  @override
  Future<ResponseBody> fetch(RequestOptions o, Stream<Uint8List>? body, Future<void>? cancel) async {
    final path = o.uri.path.replaceFirst('/api', '');
    Map<String, dynamic>? b;
    if (o.data is String && (o.data as String).isNotEmpty) b = jsonDecode(o.data as String) as Map<String, dynamic>;
    calls.add(Call(o.method, path, o.uri.queryParameters, b));
    final h = _match(o.method, path);
    final (status, res) = h != null ? h(o, b) : (o.method == 'GET' ? (200, page([])) : (204, null));
    return ResponseBody.fromString(res == null ? '' : jsonEncode(res), status, headers: {
      Headers.contentTypeHeader: ['application/json'],
    });
  }

  @override
  void close({bool force = false}) {}
}

Map<String, Object> data(Object d) => {'data': d};
Map<String, Object> page(List<Object> items, {bool more = false}) => {
      'data': items,
      'meta': {'page': 1, 'limit': 20, 'total': items.length, 'has_more': more},
    };

Map<String, Object> user({int id = 1, String username = 'ali', bool verified = true}) => {
      'id': id,
      'username': username,
      'email': '$username@x.uz',
      'email_verified': verified,
      'display_name': username == 'ali' ? 'Ali Valiyev' : '',
      'created_at': '2026-01-01T00:00:00Z',
    };

Map<String, Object> post({int id = 10, String slug = 'hello', String author = 'bob', int userId = 2, String status = 'published', int claps = 3, bool bookmarked = false}) => {
      'id': id,
      'title': 'Post $id title',
      'subtitle': 'Sub $id',
      'slug': slug,
      'status': status,
      'body': '## Heading\n\nFirst paragraph with **bold** text.\n\n- item one\n- item two',
      'reading_time': 4,
      'published_at': '2026-10-01T10:00:00Z',
      'author': author,
      'user_id': userId,
      'tags': ['go', 'flutter'],
      'claps': claps,
      'my_claps': 0,
      'comments_count': 2,
      'bookmarked': bookmarked,
      'created_at': '2026-10-01T10:00:00Z',
      'updated_at': '2026-10-01T10:00:00Z',
    };

Map<String, Object> guard(List<String> codes, {bool wildcard = false}) => data({
      'roles': [
        {
          'name': 'r',
          'wildcard': wildcard,
          'permissions': [
            for (final c in codes) {'resource': c.split('.')[0], 'action': c.split('.')[1]},
          ],
        },
      ],
    });

/// Common reader backend: one post by bob, bob's profile, me = ali.
FakeApi readerApi({List<String> perms = const ['post.create']}) {
  final api = FakeApi();
  api.json('GET /me', data(user()));
  api.json('GET /guard/auth/me', guard(perms));
  api.json('GET /posts', page([post(), post(id: 11, slug: 'second', author: 'cat', userId: 3)]));
  api.json('GET /me/for-you', page([post()]));
  api.json('GET /posts/trending', data([post(id: 12, slug: 'hot')]));
  api.json('GET /slug/:slug', data(post()));
  api.json('GET /posts/:id', data(post()));
  api.json('GET /users/:u', data({'id': 2, 'username': 'bob', 'display_name': 'Bob', 'created_at': 'x', 'followers': 5, 'posts': 1}));
  api.json('GET /posts/:id/series', {'title': 'none'}, 404);
  api.json('GET /posts/:id/highlights', data({'top': null, 'mine': null}));
  api.json('GET /me/notifications', {'data': [], 'meta': {'unread': 0}});
  api.json('GET /tags', data([{'name': 'go', 'count': 3}, {'name': 'flutter', 'count': 2}]));
  api.json('GET /config', data({'captcha_site_key': ''}));
  return api;
}

/// Boots the whole app against `api`. `signedIn` seeds a token.
Future<(FakeApi, TokenStore)> boot(WidgetTester tester, FakeApi api, {bool signedIn = true, Map<String, Object> prefs = const {}, Size size = const Size(430, 1600)}) async {
  SharedPreferences.setMockInitialValues({'iblog.lang': 'en', ...prefs});
  final sp = await SharedPreferences.getInstance();
  final tokens = TokenStore(MemoryTokenPersistence(), signedIn ? const StoredToken('t', 'x') : null);
  await tester.binding.setSurfaceSize(size);
  addTearDown(() => tester.binding.setSurfaceSize(null));
  await tester.pumpWidget(ProviderScope(
    retry: noRetry,
    overrides: [
      sharedPrefsProvider.overrideWithValue(sp),
      tokenStoreProvider.overrideWithValue(tokens),
      httpProvider.overrideWithValue(
        HttpClient(tokens: tokens, locale: () => 'en', baseUrl: 'http://t/api', dio: Dio()..httpClientAdapter = api),
      ),
    ],
    child: const IBlogApp(),
  ));
  await settle(tester);
  return (api, tokens);
}

/// pumpAndSettle that tolerates endless spinners: pumps a fixed number of frames.
Future<void> settle(WidgetTester tester, [int frames = 12]) async {
  for (var i = 0; i < frames; i++) {
    await tester.pump(const Duration(milliseconds: 60));
  }
}

/// Navigates with the app's router.
Future<void> go(WidgetTester tester, String location) async {
  final ctx = tester.element(find.byType(Navigator).first);
  final router = ProviderScope.containerOf(ctx).read(routerProvider);
  router.push(location);
  await settle(tester);
}
